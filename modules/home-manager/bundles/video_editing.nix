{
  lib,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    svt-av1
    handbrake
    ffmpeg
    mkvtoolnix
    kdePackages.kdenlive
    davinci-resolve
  ];

  # Keep MKVToolNix launchable without offering it as a media player.
  xdg.desktopEntries."org.bunkus.mkvtoolnix-gui" = {
    name = "MKVToolNix GUI";
    genericName = "Matroska files creator and tools";
    exec = "mkvtoolnix-gui %F";
    icon = "mkvtoolnix-gui";
    terminal = false;
    categories = ["AudioVideo" "AudioVideoEditing"];
    mimeType = [];
  };
  xdg.mimeApps.associations.removed = lib.genAttrs [
    "application/x-mkvtoolnix-gui-settings"
    "video/x-matroska-3d"
    "video/x-matroska"
    "audio/x-matroska"
    "video/webm"
    "audio/webm"
  ] (_: "org.bunkus.mkvtoolnix-gui.desktop");
}
