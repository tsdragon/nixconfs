{pkgs, ...}: let
  command = "${pkgs.python3}/bin/python3 ${./fan_controller.py}";
in {
  boot.kernelModules = ["nct6775"];
  environment.systemPackages = [pkgs.lm_sensors];

  # Only one service may write to the fan controller.
  systemd.services.coolercontrold.enable = false;
  systemd.services.cpu-fan-curve = {
    description = "CPU radiator, case fan and pump curves with watchdog fallback";
    wantedBy = ["multi-user.target"];
    after = ["systemd-modules-load.service"];
    unitConfig = {
      StartLimitIntervalSec = 60;
      StartLimitBurst = 3;
    };
    serviceConfig = {
      Type = "notify";
      NotifyAccess = "main";
      ExecStart = command;
      ExecStopPost = "${command} --fallback";
      Restart = "on-failure";
      RestartSec = 3;
      WatchdogSec = 10;
      WatchdogSignal = "SIGKILL";
      TimeoutStartSec = 15;
      TimeoutStopSec = 5;
      RuntimeDirectory = "cpu-fan-curve";
      NoNewPrivileges = true;
      ProtectHome = true;
      PrivateTmp = true;
      LimitCORE = 0;
      UMask = "0022";
    };
  };

  # During suspend the control loop cannot respond to temperature changes.
  systemd.services.cpu-fan-curve-sleep = {
    description = "Release software fan control during system sleep";
    wantedBy = ["sleep.target"];
    before = ["sleep.target"];
    unitConfig.StopWhenUnneeded = true;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.systemd}/bin/systemctl stop cpu-fan-curve.service";
      ExecStop = "${pkgs.systemd}/bin/systemctl start cpu-fan-curve.service";
      TimeoutSec = 20;
    };
  };
}
