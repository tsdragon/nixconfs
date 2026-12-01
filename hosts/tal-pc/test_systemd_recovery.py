"""Exercise systemd recovery against fake hwmon files, never real fans."""
import importlib.util
import json
import os
from pathlib import Path
import shlex
import signal
import subprocess
import sys
import time

python, controller = sys.argv[1:]
root = Path('/run/cpu-fan-safety-test-' + str(os.getpid()))
root.mkdir(mode=0o700)
hwmon = root / 'hwmon'
hwmon.mkdir()
chip = hwmon / 'hwmon8'
cpu = hwmon / 'hwmon4'
chip.mkdir()
cpu.mkdir()
(chip / 'name').write_text('nct6799')
(cpu / 'name').write_text('k10temp')
(cpu / 'temp1_label').write_text('Tctl')
(cpu / 'temp1_input').write_text('45000')
for ch in (1, 2, 5, 7):
    (chip / f'pwm{ch}').write_text('255')
    (chip / f'pwm{ch}_enable').write_text('5')
    for p in range(1, 6):
        (chip / f'pwm{ch}_auto_point{p}_pwm').write_text('255')
unit = 'cpu-fan-recovery-test-' + str(os.getpid())
units = [unit, unit + '-execfail']

def run(args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check, timeout=20)

def props(name):
    out = run(['systemctl', 'show', name, '-p', 'MainPID', '-p', 'ActiveState',
               '-p', 'SubState', '-p', 'Result', '-p', 'NRestarts']).stdout
    return dict(line.split('=', 1) for line in out.splitlines())

def wait_for(predicate, timeout=30):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if predicate():
            return
        time.sleep(.05)
    raise AssertionError('timed out waiting for condition')

def automatic():
    return all((chip / f'pwm{ch}_enable').read_text().strip() == '5'
               and (chip / f'pwm{ch}').read_text().strip() == '255'
               for ch in (1, 2, 5, 7))

fallback = shlex.join([python, controller, '--hwmon-root', str(hwmon), '--fallback'])
try:
    run(['systemd-run', '--unit=' + unit, '-p', 'Type=notify', '-p', 'NotifyAccess=main',
         '-p', 'WatchdogSec=3s', '-p', 'WatchdogSignal=SIGKILL', '-p', 'Restart=on-failure',
         '-p', 'RestartSec=1s', '-p', 'StartLimitIntervalSec=60s', '-p', 'StartLimitBurst=3',
         '-p', 'TimeoutStartSec=10s', '-p', 'TimeoutStopSec=3s', '-p', 'LimitCORE=0',
         '-p', 'ExecStopPost=' + fallback,
         python, controller, '--hwmon-root', str(hwmon), '--state-file', str(root / 'state.json')])
    old = int(props(unit)['MainPID'])
    assert old > 0
    os.kill(old, signal.SIGSTOP)
    wait_for(automatic, 10)
    print('PASS: stalled control loop killed by systemd watchdog; full-duty hardware-auto fallback observed', flush=True)
    wait_for(lambda: props(unit)['SubState'] == 'running' and int(props(unit)['MainPID']) not in (0, old), 10)
    print('PASS: watchdog recovery restarted controller with new PID', flush=True)
    (cpu / 'temp1_input').write_text('invalid')
    wait_for(lambda: props(unit)['Result'] == 'start-limit-hit', 30)
    assert automatic()
    print('PASS: invalid sensor exhausted restart limit; hardware-auto full duty remains', flush=True)

    for ch in (1, 2, 5, 7):
        (chip / f'pwm{ch}_enable').write_text('1')
        (chip / f'pwm{ch}').write_text('38')
    broken = root / 'bad-executable'
    broken.write_text('#!/does-not-exist-fan-recovery-test\n')
    broken.chmod(0o755)
    run(['systemd-run', '--unit=' + units[1], '-p', 'Type=exec',
         '-p', 'ExecStopPost=' + fallback, str(broken)], check=False)
    wait_for(lambda: props(units[1])['ActiveState'] == 'failed', 10)
    assert automatic()
    print('PASS: executable startup failure also runs hardware-auto recovery', flush=True)
finally:
    for name in units:
        run(['systemctl', 'stop', name], check=False)
        run(['systemctl', 'reset-failed', name], check=False)
    import shutil
    shutil.rmtree(root)
