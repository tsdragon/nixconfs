{pkgs, ...}: {
  imports = [./hardware-configuration.nix];

  networking.hostName = "tal-laptop";
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;
  time.timeZone = "America/Edmonton";
  i18n.defaultLocale = "en_CA.UTF-8";
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 2;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  # Unlock the persistent root/swap container before LVM activation and resume.
  boot.initrd.systemd.enable = true;
  boot.initrd.services.lvm.enable = true;
  boot.initrd.luks.devices.cryptlaptop.device = "/dev/disk/by-uuid/c4860105-5b0f-417c-bf70-ff6748503375";
  boot.initrd.kernelModules = ["i915"];
  boot.resumeDevice = "/dev/mapper/t450-swap";
  powerManagement.enable = true;
  fileSystems."/".options = ["compress=zstd:3" "noatime"];
  fileSystems."/home".options = ["compress=zstd:3" "noatime"];

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    max-jobs = 1;
    cores = 2;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = [pkgs.intel-vaapi-driver];
    };
    bluetooth = {
      enable = true;
      powerOnBoot = false;
    };
  };

  services = {
    desktopManager.plasma6.enable = true;
    displayManager = {
      plasma-login-manager.enable = true;
      defaultSession = "plasma";
    };
    libinput = {
      enable = true;
      touchpad = {
        tapping = true;
        naturalScrolling = true;
      };
    };
    power-profiles-daemon.enable = true;
    thermald.enable = true;
    fstrim.enable = true;
    fwupd.enable = true;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };
  };
  security.rtkit.enable = true;
  # Lower-priority default so the user's writable ~/.config/baloofilerc wins.
  environment.etc."xdg/baloofilerc".text = ''
    [Basic Settings]
    Indexing-Enabled=false
  '';

  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    konsole
    elisa
    discover
    khelpcenter
    oxygen
  ];

  programs = {
    zsh.enable = true;
    git.enable = true;
    firefox.enable = true;
    nix-ld.enable = true;
    neovim = {
      enable = true;
      defaultEditor = true;
      viAlias = true;
      vimAlias = true;
    };
    steam = {
      enable = true;
      remotePlay.openFirewall = false;
      dedicatedServer.openFirewall = false;
      localNetworkGameTransfers.openFirewall = false;
    };
    gamemode.enable = true;
    nh = {
      enable = true;
      flake = "/home/tal/.config/nixconfs";
    };
  };

  users.users.tal = {
    isNormalUser = true;
    uid = 1000;
    description = "Tal";
    extraGroups = ["wheel" "networkmanager" "gamemode"];
    shell = pkgs.zsh;
    # The local login password is set during installation.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA484MP1BhhUYjwZUOVGnulx5IQ1WQWvjfO8So6T5AvB tal@steakdrake.co"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMK3walS12TrnSllj6gsanpPh/upnQZKSZcJEx6Mwroi tal@adminbox"
    ];
  };

  environment.systemPackages = with pkgs; [
    gcc
    gnumake
    pkg-config
    python3
    nodejs
    ripgrep
    fd
    curl
    wget
    rsync
    unzip
    nil
    alejandra
    home-manager
    pciutils
    usbutils
    libva-utils
    vulkan-tools
  ];
  fonts.packages = [pkgs.nerd-fonts.jetbrains-mono];
  system.stateVersion = "26.05";
}
