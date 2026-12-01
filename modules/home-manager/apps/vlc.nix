{default ? false}: {
  lib,
  pkgs,
  ...
}: {
  home.packages = [pkgs.vlc];
  xdg.mimeApps.defaultApplications = import ./media-defaults.nix {inherit lib default;} "vlc.desktop";
}
