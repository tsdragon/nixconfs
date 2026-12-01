{config, ...}: let
  secrets = import ../../secrets/location.nix;
in {
  programs.firefox.profiles.${config.home.username}.settings = {
    "geo.enabled" = true;
    "geo.provider.network.url" = secrets.myLocation;
    "geo.provider.testing" = true;
    "geo.provider.use_geoclue" = false;
  };
}
