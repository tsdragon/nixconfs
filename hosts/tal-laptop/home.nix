{pkgs, ...}: {
  imports = [
    ../../modules/home-manager/desktop
    ../../modules/home-manager/apps/git.nix
    ../../modules/home-manager/apps/zsh.nix
    ../../modules/home-manager/apps/ghostty.nix
    ../../modules/home-manager/apps/firefox.nix
    ../../modules/home-manager/apps/vscode.nix
    ../../modules/home-manager/apps/opencode.nix
    (import ../../modules/home-manager/apps/mpv.nix {})
    ../../modules/home-manager/apps/luciole.nix
  ];
  home = {
    username = "tal";
    homeDirectory = "/home/tal";
    stateVersion = "26.05";
  };
  programs.home-manager.enable = true;
  # Building V8 for yt-dlp is too costly on the T450.
  programs.mpv.package = pkgs.mpv.override {youtubeSupport = false;};
  xdg.enable = true;
  systemd.user.startServices = "sd-switch";
}
