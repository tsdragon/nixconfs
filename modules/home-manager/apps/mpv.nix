{default ? false}: {lib, ...}: {
  programs.mpv = {
    enable = true;
    config = {
      vo = "gpu-next";
      hwdec = "auto-safe";
    };
  };
  xdg.mimeApps.defaultApplications = import ./media-defaults.nix {inherit lib default;} "mpv.desktop";
}
