import pathlib
import unittest

import fan_controller
from fan_controller import curve, Hardware, Policy

class CurveTests(unittest.TestCase):
    def test_approved_curve_points_and_strict_emergency(self):
        self.assertEqual(curve(45000), {1: 15, 2: 30, 5: 15, 7: 40})
        self.assertEqual(curve(90000), {1: 15, 2: 70, 5: 15, 7: 50})
        self.assertEqual(curve(67500), {1: 15, 2: 50, 5: 15, 7: 45})
        self.assertEqual(curve(92000), {1: 15, 2: 77.5, 5: 15, 7: 55})
        self.assertEqual(curve(94000), {1: 15, 2: 85, 5: 15, 7: 60})
        self.assertEqual(curve(94001), {1: 100, 2: 100, 5: 100, 7: 100})

class StateTests(unittest.TestCase):
    def test_latched_emergency_requires_continuous_cooldown(self):
        p = Policy()
        self.assertEqual(p.update(95000, 0)[1], 100)
        self.assertEqual(p.update(90000, 1)[1], 100)
        self.assertEqual(p.update(92000, 5)[1], 100)
        self.assertEqual(p.update(90000, 6)[1], 100)
        self.assertEqual(p.update(90000, 15)[1], 100)
        self.assertEqual(p.update(90000, 16)[1], 95)
        self.assertFalse(p.emergency)
        self.assertEqual(p.update(95000, 17)[1], 100)

    def test_downward_smoothing_but_immediate_increase(self):
        p = Policy()
        self.assertEqual(p.update(45000, 0)[2], 30)
        self.assertEqual(p.update(90000, 1)[2], 70)
        self.assertEqual(p.update(45000, 2)[2], 65)
        self.assertEqual(p.update(45000, 3)[2], 60)

    def test_invalid_temperature_is_rejected(self):
        for t in (0, -1, 115001):
            with self.assertRaises(ValueError):
                curve(t)

class HardwareTests(unittest.TestCase):
    def setUp(self):
        import tempfile
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.controller = self.root / 'hwmon9'
        self.cpu = self.root / 'hwmon3'
        self.controller.mkdir()
        self.cpu.mkdir()
        (self.controller / 'name').write_text('nct6799\n')
        (self.cpu / 'name').write_text('k10temp\n')
        (self.cpu / 'temp1_label').write_text('Tctl\n')
        (self.cpu / 'temp1_input').write_text('45000\n')
        for ch in (1, 2, 5, 7):
            for suffix, value in (('', 255), ('_enable', 5)):
                (self.controller / f'pwm{ch}{suffix}').write_text(str(value))
            for point in range(1, 6):
                (self.controller / f'pwm{ch}_auto_point{point}_pwm').write_text('51')

    def test_manual_outputs_match_policy_and_readback(self):
        h = Hardware(self.root)
        self.assertEqual(h.temperature(), 45000)
        h.apply(curve(45000))
        self.assertEqual((self.controller / 'pwm2').read_text().strip(), '77')
        self.assertEqual((self.controller / 'pwm7').read_text().strip(), '102')
        self.assertEqual((self.controller / 'pwm1_enable').read_text().strip(), '1')

    def test_fallback_is_full_speed_hardware_auto_and_idempotent(self):
        h = Hardware(self.root)
        h.apply(curve(45000))
        h.fallback()
        h.fallback()
        for ch in (1, 2, 5, 7):
            self.assertEqual((self.controller / f'pwm{ch}_enable').read_text().strip(), '5')
            for point in range(1, 6):
                self.assertEqual((self.controller / f'pwm{ch}_auto_point{point}_pwm').read_text().strip(), '255')

    def test_daemon_heartbeats_and_invalid_sensor_recovers(self):
        import os
        import socket
        import subprocess
        import sys
        import time
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
        self.addCleanup(sock.close)
        address = str(self.root / 'notify.sock')
        sock.bind(address)
        sock.settimeout(8)
        env = dict(os.environ, NOTIFY_SOCKET=address)
        proc = subprocess.Popen([sys.executable, fan_controller.__file__, '--hwmon-root', str(self.root),
                                 '--state-file', str(self.root / 'status.json')],
                                env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            message = sock.recv(4096).decode()
            self.assertIn('READY=1', message)
            self.assertIn('WATCHDOG=1', message)
            self.assertEqual((self.controller / 'pwm2').read_text().strip(), '77')
            (self.cpu / 'temp1_input').write_text('invalid')
            stdout, stderr = proc.communicate(timeout=8)
            self.assertNotEqual(proc.returncode, 0)
            for ch in (1, 2, 5, 7):
                self.assertEqual((self.controller / f'pwm{ch}_enable').read_text().strip(), '5')
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.communicate(timeout=8)

    def test_invalid_cpu_read_is_not_accepted(self):
        h = Hardware(self.root)
        (self.cpu / 'temp1_input').write_text('garbage')
        with self.assertRaises(ValueError):
            h.temperature()

if __name__ == '__main__':
    unittest.main()
