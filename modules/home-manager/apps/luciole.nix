{
  inputs,
  pkgs,
  ...
}: {
  home.packages = [inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default];
  xdg.mimeApps.defaultApplications."inode/directory" = "dev.noctalia.luciole.desktop";
}
