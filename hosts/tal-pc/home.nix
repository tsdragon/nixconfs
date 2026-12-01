{
  config,
  pkgs,
  lib,
  inputs,
  ...
}: let
  carlaOutput = pkgs.callPackage ../../modules/home-manager/apps/carla-output.nix {};
  curseforge = pkgs.appimageTools.wrapType2 {
    pname = "curseforge";
    version = "1.327.0-43047";
    src = pkgs.fetchurl {
      url = "https://curseforge.overwolf.com/electron/linux/CurseForge-1.327.0-43047.AppImage";
      hash = "sha512-ajcSve2Wq1CgocS5zWlmdfb0pI0C+JqNvbFx6Vm9j9/fW1Q/u2dnnNvNGmi0gulEXp7tnRkYCCc7rfwtjKcoNw==";
    };
    extraInstallCommands = ''
      mkdir -p "$out/share/applications"
      cp ${pkgs.makeDesktopItem {
        name = "curseforge";
        desktopName = "CurseForge";
        comment = "Manage World of Warcraft addons";
        exec = "curseforge %U";
        categories = ["Game"];
        mimeTypes = ["x-scheme-handler/curseforge"];
      }}/share/applications/curseforge.desktop "$out/share/applications/"
    '';
  };
in {
  imports = [
    ./firefox-location.nix
    ../../modules/home-manager/desktop
    ../../modules/home-manager/apps/git.nix
    ../../modules/home-manager/apps/zsh.nix
    ../../modules/home-manager/apps/ghostty.nix
    ../../modules/home-manager/apps/firefox.nix
    ../../modules/home-manager/apps/vscode.nix
    ../../modules/home-manager/apps/opencode.nix
    (import ../../modules/home-manager/apps/vlc.nix {})
    (import ../../modules/home-manager/apps/mpv.nix {default = true;})
    ../../modules/home-manager/apps/luciole.nix
    ../../modules/home-manager/apps/kitty.nix
    ../../modules/home-manager/apps/obsidian.nix
    ../../modules/home-manager/bundles/3d.nix
    ../../modules/home-manager/bundles/android_dev.nix
    ../../modules/home-manager/bundles/messaging.nix
    ../../modules/home-manager/bundles/photos.nix
    ../../modules/home-manager/bundles/ripping.nix
    ../../modules/home-manager/bundles/video_editing.nix
    ../../modules/home-manager/apps/parsec.nix
    ../../modules/home-manager/apps/postybirb.nix
    #../../modules/home-manager/apps/roon.nix
    ../../modules/home-manager/apps/hermes-desktop.nix
    ../../modules/home-manager/bundles/streaming.nix
    #../../modules/home-manager/apps/vnyan.nix
  ];

  nixpkgs.config.allowUnfree = true;

  # WORKAROUND(2026-12-01): rusty-v8 150.4.0 fails during GN configuration.
  programs.mpv = {
    package = pkgs.mpv.override {
      yt-dlp = pkgs.yt-dlp.override {jsRuntime = pkgs.nodejs;};
    };
    config.ytdl-raw-options = "js-runtimes=node";
  };

  home = {
    username = "tal";
    homeDirectory = "/home/tal";
  };

  programs = {
    home-manager.enable = true;
    #roon-client.enable = true;
    #vnyan.enable = true;
  };

  home.packages = with pkgs; [
    gimp-with-plugins
    onlyoffice-desktopeditors
    tidal-hifi
    roomeqwizard
    carlaOutput
    curseforge
  ];

  xdg.dataFile."carla/ladspa/libdeep_filter_ladspa.so".source = "${pkgs.deepfilternet}/lib/ladspa/libdeep_filter_ladspa.so";

  systemd.user.services.carla-output = {
    Unit = {
      Description = "Carla audio processing";
      ConditionPathExists = "%E/carla/output-eq.carxp";
      After = ["pipewire.service" "pipewire-pulse.service" "wireplumber.service"];
      Wants = ["pipewire.service" "pipewire-pulse.service" "wireplumber.service"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      ExecStart = "${carlaOutput}/bin/carla-output run";
      Restart = "on-failure";
      RestartSec = 3;
      TimeoutStopSec = 5;
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  systemd.user.startServices = "sd-switch";

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  home.stateVersion = "24.11"; # Match your NixOS state version
}
