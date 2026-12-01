# Workstation fan control

The active controller is `cpu-fan-curve.service`. `fan_controller.py` controls the fans; `fan-control.nix` defines the units. CoolerControl's daemon is disabled to prevent competing PWM writers. Its GUI package can remain installed.

## Channels and policy

Tal identified these NCT6799 channels during CoolerControl testing: 1 is the rear case fan, 2 is the CPU radiator fans, 5 is the top case fans, and 7 is the Liquid Freezer III pump. This is owner identification, not an independent physical wiring inspection.

All curves use `k10temp` CPU Tctl. Device paths are resolved by name, not a fixed hwmon number.

| CPU Tctl | Radiator, channel 2 | Case, channels 1 and 5 | Pump, channel 7 |
|---|---:|---:|---:|
| At or below 45 C | 30% | 15% | 40% |
| 45 to 90 C | Linear 30% to 70% | 15% | Linear 40% to 50% |
| 90 to 94 C | Linear 70% to 85% | 15% | Linear 50% to 60% |
| Strictly above 94 C | 100% | 100% | 100% |

Emergency full speed stays latched until Tctl remains strictly below 91 C for 10 continuous seconds. Upward changes are immediate at the next one-second update. Downward changes are limited to five percentage points per second. The 91 C / 10 second release rule is Ada's selected implementation default, not a measured optimum.

Tal confirmed reliable radiator startup at 30%. Every controller start gives all owned channels a two-second full-speed startup pulse before applying the curve. Reported PWM values are quantized to 0-255.

## Failure and sleep behavior

The service sends systemd readiness/watchdog messages only after successful temperature reads and fan-duty writes/readbacks. A missed heartbeat for 10 seconds causes systemd to kill the main process. ExecStopPost independently runs the fallback helper, including after a failed start. Restarts wait three seconds and are limited to three starts within 60 seconds.

Fallback sets channels 1, 2, 5, and 7 to Smart Fan IV hardware automatic mode with flat 100% hardware curves. This intentionally avoids relying on an unverified onboard temperature source. It does not restore original BIOS curve points. The pre-activation hardware register snapshot is retained with the activation recovery files.

Invalid temperature input aborts software control and invokes fallback. Successful reads of a sensor that internally returns stale cached values are not independently detectable here. A stalled kernel, failed controller, or permanently blocked driver can prevent software recovery.

The sleep hook stops the controller before sleep and starts it afresh after resume. Its stop/start commands were exercised without suspending the workstation. Actual suspend/resume and actual reboot were not exercised.

## Operations

```sh
systemctl status cpu-fan-curve.service
journalctl -u cpu-fan-curve.service
cat /run/cpu-fan-curve/status.json
```

Stopping the service deliberately invokes full-speed hardware-auto fallback:

```sh
sudo systemctl stop cpu-fan-curve.service
```

Do not restart CoolerControl as another writer while this service is controlling the same channels.

## Selective activation and the next rebuild

The checkout already had unrelated pending system and Home Manager edits. Only the two fan-control unit derivations were built and activated; no whole-system switch was run.

Persistent live overrides are:

- `/etc/systemd/system.control/cpu-fan-curve.service`, a link to the built controller unit.
- `/etc/systemd/system.control/cpu-fan-curve-sleep.service`, a link to the built sleep hook.
- `/etc/systemd/system.control/sleep.target.wants/cpu-fan-curve-sleep.service`, its sleep dependency.
- `/etc/systemd/system.control/coolercontrold.service`, a `/dev/null` mask.

The active system already wanted cpu-fan-curve from multi-user.target. Both boot and sleep dependencies were read back. Store paths are GC-rooted by `units` and `units-1` links under the activation directory named by `~/.local/state/fan-control-activation-latest`.

These overrides outrank NixOS-generated units. After an authorized normal rebuild includes the fan module, verify the generated units under `/etc/systemd/system` contain the new controller and watchdog, then remove only the listed bridge links, daemon-reload, and restart the controller. Otherwise later Nix edits could be hidden by an old bridge unit. Keep the GC roots until the generated system closure supplies the implementation.

## Tests and recovery receipts

Run `python3 -B hosts/tal-pc/test_fan_controller.py` from the repository root. It uses fake hwmon files to check the fan curves, cooldown, PWM writes, watchdog notification and fallback.

The activation recovery directory contains the previous module, pre-activation hardware registers, a private CoolerControl config copy, the GC roots, and systemd recovery test results. Do not publish the private CoolerControl config.

On the workstation, fake-hwmon systemd tests exercised a hung process, restart recovery, invalid-sensor restart exhaustion, and executable startup failure. Live tests exercised clean stop fallback, SIGSTOP watchdog detection, observed full-speed hardware-auto fallback before restart, a healthy new controller PID, and sleep-hook stop/start commands. Full-speed recovery was observed on all four owned channels.
