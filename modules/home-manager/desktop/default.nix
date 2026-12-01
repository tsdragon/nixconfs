{
  config,
  lib,
  pkgs,
  ...
}: let
  mimeappsSeed = (pkgs.formats.ini {}).generate "mimeapps.list" {
    "Added Associations" = lib.mapAttrs (_: lib.concatStringsSep ";") config.xdg.mimeApps.associations.added;
    "Removed Associations" = lib.mapAttrs (_: lib.concatStringsSep ";") config.xdg.mimeApps.associations.removed;
    "Default Applications" = lib.mapAttrs (_: lib.concatStringsSep ";") config.xdg.mimeApps.defaultApplications;
  };
in {
  imports = [
    ../base/identity.nix
    ../themes/kvantum_themes.nix
  ];

  home.packages = with pkgs; [
    shared-mime-info
    whitesur-kde
    kde-gruvbox
    nerd-fonts.jetbrains-mono
    kdePackages.qtstyleplugin-kvantum
  ];
  qt = {
    enable = true;
    platformTheme.name = "kde";
    style = {
      name = "kvantum";
      package = pkgs.kdePackages.qtstyleplugin-kvantum;
    };
  };
  fonts.fontconfig.enable = true;
  xdg = {
    enable = true;
    mime.enable = true;
    systemDirs.data = ["${config.home.profileDirectory}/share"];
    # KDE saves “Open With” choices here, so the initial defaults need a writable file.
    mimeApps.enable = false;
  };

  home.activation.mimeappsSeed = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [ ! -e "${config.xdg.configHome}/mimeapps.list" ]; then
      run install -m 0644 ${mimeappsSeed} "${config.xdg.configHome}/mimeapps.list"
    fi
  '';

  # Kvantum Manager edits this custom theme, so keep it writable.
  home.activation.kvantumThemeSeed = lib.hm.dag.entryAfter ["linkGeneration"] ''
    if [ ! -e "${config.xdg.configHome}/Kvantum/WhiteSurDark#/WhiteSurDark#.kvconfig" ]; then
      run install -D -m 0644 "${./kvantum}/WhiteSurDark#/WhiteSurDark#.kvconfig" \
        "${config.xdg.configHome}/Kvantum/WhiteSurDark#/WhiteSurDark#.kvconfig"
    fi
  '';
}
