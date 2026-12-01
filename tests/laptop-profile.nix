{flake}: let
  c = flake.nixosConfigurations.tal-laptop.config;
  h = flake.homeConfigurations."tal@tal-laptop".config;
  inherit (flake.inputs.nixpkgs.lib) assertMsg;
in
  assert assertMsg (builtins.any (s: s.device == c.boot.resumeDevice) c.swapDevices) "Resume must use the configured disk swap";
  assert assertMsg (c.boot.initrd.systemd.enable && c.boot.initrd.luks.devices != {}) "Unlock the disk in initrd before resume";
  assert assertMsg (!c.services.openssh.settings.PasswordAuthentication && !c.services.openssh.settings.KbdInteractiveAuthentication && c.users.users.tal.openssh.authorizedKeys.keys != []) "Keep laptop SSH key-only and provision a login key";
  assert assertMsg (!(builtins.any (f: f.target == ".config/baloofilerc") (builtins.attrValues h.home.file))) "Leave the user's baloofilerc writable"; {
    systemDerivation = c.system.build.toplevel.drvPath;
    homeDerivation = h.home.activationPackage.drvPath;
  }
