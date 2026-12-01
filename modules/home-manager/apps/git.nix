{
  pkgs,
  inputs,
  config,
  lib,
  ...
}: {
  imports = [../base/identity.nix];

  programs.git = {
    enable = true;
    settings = {
      user = {
        name = config.identity.name;
        email = config.identity.git_email;
      };
      pull.rebase = false;
    };
  };
}
