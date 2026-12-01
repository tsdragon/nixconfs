{flake}: let
  inherit (flake.inputs.nixpkgs.lib) assertMsg;
  pc = flake.homeConfigurations."tal@tal-pc".config;
  laptop = flake.homeConfigurations."tal@tal-laptop".config;
  guiFiles = [".config/mimeapps.list" ".config/gtk-3.0/settings.ini" ".config/gtk-4.0/settings.ini"];
  claimsGuiFile = c: builtins.any (f: builtins.elem f.target guiFiles) (builtins.attrValues c.home.file);
in
  assert assertMsg (!(claimsGuiFile pc)) "Leave the PC's MIME and GTK settings writable";
  assert assertMsg (!(claimsGuiFile laptop)) "Leave the laptop's MIME and GTK settings writable";
  assert assertMsg (!(builtins.hasAttr "geo.provider.network.url" laptop.programs.firefox.profiles.tal.settings)) "Keep the PC's fixed location off the laptop"; true
