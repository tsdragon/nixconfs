{
  lib,
  pkgs,
  ...
}: let
  rgbDetectors =
    pkgs.runCommand "warm-white-rgb-detectors" {
      nativeBuildInputs = [pkgs.openrgb pkgs.jq];
    } ''
      # Enumerate this build's detectors in the hardware-free Nix sandbox.
      export HOME="$TMPDIR" QT_QPA_PLATFORM=offscreen
      mkdir -p "$out" "$TMPDIR/config"
      openrgb --noautoconnect --config "$TMPDIR/config" --list-devices
      jq -e '
        ["EVGA GeForce RTX 3080 Ti FTW3 Ultra", "ENE SMBus DRAM"] as $allow
        | .Detectors.detectors as $detectors
        | if (($detectors | type) == "object"
              and all($allow[]; . as $name | $detectors | has($name)))
          then {Detectors: {detectors: ($detectors | with_entries(
            .key as $name | .value = ($allow | index($name) != null)
          ))}}
          else error("Missing expected OpenRGB detectors")
          end
      ' "$TMPDIR/config/OpenRGB.json" > "$out/OpenRGB.json"
    '';
in {
  boot.kernelModules = ["i2c-dev" "i2c-piix4"];

  systemd.services.warm-white-rgb = {
    description = "Set RAM and GPU lighting to dim warm white";
    wantedBy = ["multi-user.target"];
    after = ["systemd-modules-load.service" "systemd-udev-trigger.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      RuntimeDirectory = "warm-white-rgb";
      WorkingDirectory = "/run/warm-white-rgb";
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      ExecStartPre = "${pkgs.systemd}/bin/udevadm settle --timeout=10";
      ExecStart = lib.escapeShellArgs [
        "${pkgs.openrgb}/bin/openrgb"
        "--noautoconnect"
        "--config"
        rgbDetectors
        "--device"
        "ENE DRAM"
        "--mode"
        "Static"
        "--color"
        "4D4033"
        "--device"
        "EVGA GeForce RTX 3080 Ti FTW3 Ultra"
        "--mode"
        "Direct"
        "--color"
        "4D2033"
      ];
    };
  };
}
