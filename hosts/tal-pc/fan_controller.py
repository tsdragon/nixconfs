"""NCT6799 controller for Tal's workstation. Percentages are PWM duty."""

import argparse
import json
import os
from pathlib import Path
import signal
import socket
import time


class Hardware:
    channels = (1, 2, 5, 7)

    def __init__(self, root='/sys/class/hwmon'):
        self.root = Path(root)
        matches = [p for p in self.root.glob('hwmon*')
                   if (p / 'name').read_text().strip() == 'nct6799']
        if len(matches) != 1:
            raise RuntimeError('expected exactly one nct6799 controller')
        self.controller = matches[0]

    def temperature(self):
        cpus = [p for p in self.root.glob('hwmon*')
                if (p / 'name').read_text().strip() == 'k10temp']
        if len(cpus) != 1 or (cpus[0] / 'temp1_label').read_text().strip() != 'Tctl':
            raise RuntimeError('CPU Tctl source not found')
        value = int((cpus[0] / 'temp1_input').read_text())
        curve(value)  # Validate before any normal-control output.
        return value

    def write(self, filename, value):
        (self.controller / filename).write_text(str(value) + '\n')

    def apply(self, duties):
        for ch in self.channels:
            value = int(duties[ch] * 255 / 100 + 0.5)
            if not 0 <= value <= 255:
                raise ValueError('invalid PWM duty')
            mode = int((self.controller / f'pwm{ch}_enable').read_text())
            if mode not in (0, 1):
                self.write(f'pwm{ch}_enable', 1)
            current = int((self.controller / f'pwm{ch}').read_text())
            if current != value:
                self.write(f'pwm{ch}', value)
            if int((self.controller / f'pwm{ch}').read_text()) != value:
                raise RuntimeError(f'PWM readback mismatch on channel {ch}')

    def fallback(self):
        errors = []
        for ch in self.channels:
            try:
                # A flat 100% curve keeps the fans at full speed regardless of which sensor the chip uses.
                self.write(f'pwm{ch}_enable', 0)
                self.write(f'pwm{ch}', 255)
                points = sorted(self.controller.glob(f'pwm{ch}_auto_point*_pwm'))
                if not points:
                    raise RuntimeError(f'no hardware curve for channel {ch}')
                for point in points:
                    self.write(point.name, 255)
                self.write(f'pwm{ch}_enable', 5)
                if int((self.controller / f'pwm{ch}_enable').read_text()) != 5:
                    raise RuntimeError(f'auto-mode readback failed on channel {ch}')
            except (OSError, ValueError, RuntimeError) as exc:
                errors.append(f'channel {ch}: {exc}')
        if errors:
            raise RuntimeError('; '.join(errors))


def curve(temp):
    if not 0 < temp <= 115000:
        raise ValueError('invalid CPU temperature')
    if temp > 94000:
        return dict.fromkeys((1, 2, 5, 7), 100)
    if temp <= 45000:
        radiator = 30
    elif temp <= 90000:
        radiator = 30 + (temp - 45000) * 40 / 45000
    else:
        radiator = 70 + (temp - 90000) * 15 / 4000
    if temp <= 45000:
        pump = 40
    elif temp <= 90000:
        pump = 40 + (temp - 45000) * 10 / 45000
    else:
        pump = 50 + (temp - 90000) * 10 / 4000
    return {1: 15, 2: radiator, 5: 15, 7: pump}


class Policy:
    def __init__(self):
        self.emergency = False
        self.cool_since = None
        self.previous = None
        self.previous_time = None

    def update(self, temp, now):
        target = curve(temp)
        if temp > 94000:
            self.emergency = True
            self.cool_since = None
        elif self.emergency:
            if temp < 91000:
                if self.cool_since is None:
                    self.cool_since = now
                if now - self.cool_since >= 10:
                    self.emergency = False
                    self.cool_since = None
            else:
                self.cool_since = None
        if self.emergency:
            target = dict.fromkeys((1, 2, 5, 7), 100)
        if self.previous is not None:
            step = 5 * min(1, max(0, now - self.previous_time))
            target = {ch: max(duty, self.previous[ch] - step)
                      for ch, duty in target.items()}
        self.previous = target
        self.previous_time = now
        return target


def notify(message):
    address = os.environ.get('NOTIFY_SOCKET')
    if address:
        if address.startswith('@'):
            address = '\0' + address[1:]
        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
            sock.sendto(message.encode(), address)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hwmon-root', default='/sys/class/hwmon')
    parser.add_argument('--state-file', default='/run/cpu-fan-curve/status.json')
    parser.add_argument('--fallback', action='store_true')
    args = parser.parse_args()
    hardware = Hardware(args.hwmon_root)
    if args.fallback:
        hardware.fallback()
        print('Hardware automatic fallback: all owned channels at full duty', flush=True)
        return

    def stop(signum, frame):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    policy = Policy()
    state_path = Path(args.state_file)
    state_path.parent.mkdir(parents=True, exist_ok=True)
    ready = False
    try:
        hardware.fallback()
        time.sleep(2)  # Reliable startup pulse for case fans and pump.
        while True:
            temp = hardware.temperature()
            duties = policy.update(temp, time.monotonic())
            hardware.apply(duties)
            state = {'tctl_millicelsius': temp, 'duty_percent': duties,
                     'emergency': policy.emergency, 'updated_monotonic': time.monotonic()}
            temporary = state_path.with_suffix('.tmp')
            temporary.write_text(json.dumps(state) + '\n')
            temporary.replace(state_path)
            message = f'WATCHDOG=1\nSTATUS=Tctl {temp / 1000:.1f}C; duties {duties}'
            if not ready:
                message = 'READY=1\n' + message
                ready = True
                print('Fan controller ready; watchdog heartbeat follows successful read/write cycles', flush=True)
            notify(message)
            time.sleep(1)
    finally:
        hardware.fallback()
        print('Released all owned channels to full-duty hardware automatic fallback', flush=True)


if __name__ == '__main__':
    main()
