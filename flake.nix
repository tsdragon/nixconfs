{
  description = "Tal's NixOS configurations";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    nix-alien.url = "github:thiagokokada/nix-alien";
    vscode-server.url = "github:nix-community/nixos-vscode-server";
    nix-flatpak.url = "github:gmodena/nix-flatpak";
    hermes-agent.url = "github:NousResearch/hermes-agent";
    luciole.url = "github:noctalia-dev/luciole";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    opencode = {
      url = "github:dan-online/opencode-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nix-alien,
    vscode-server,
    nix-flatpak,
    home-manager,
    firefox-addons,
    sops-nix,
    opencode,
    ...
  } @ inputs: let
    inherit (self) outputs;
    pkgsFor = system:
      import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    # Enable unstable packages for modules that explicitly opt into them.
    pkgsUnstableFor = system:
      import inputs.nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };
    # Supported systems for your flake packages, shell, etc.
    systems = [
      "aarch64-linux"
      "i686-linux"
      "x86_64-linux"
      "aarch64-darwin"
      "x86_64-darwin"
    ];
    # This is a function that generates an attribute by calling a function you
    # pass to it, with each system as an argument
    forAllSystems = nixpkgs.lib.genAttrs systems;
  in {
    # Formatter for your nix files, available through 'nix fmt'
    # Other options beside 'alejandra' include 'nixpkgs-fmt'
    formatter = forAllSystems (system: (pkgsFor system).alejandra);

    # Your custom packages and modifications, exported as overlays
    #overlays = import ./overlays {inherit inputs;};
    # Reusable nixos modules you might want to export
    # These are usually stuff you would upstream into nixpkgs
    #nixosModules = import ./modules/nixos;
    # Reusable home-manager modules you might want to export
    # These are usually stuff you would upstream into home-manager
    #homeManagerModules = import ./modules/home-manager;

    # NixOS configuration entrypoint
    # Available through 'nixos-rebuild --flake .#your-hostname'
    nixosConfigurations = {
      tal-laptop = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [./hosts/tal-laptop/configuration.nix];
      };
      tal-pc = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs outputs;
          pkgsUnstable = pkgsUnstableFor "x86_64-linux";
        };
        modules = [
          inputs.vscode-server.nixosModules.default
          inputs.nix-flatpak.nixosModules.nix-flatpak
          ./hosts/tal-pc/configuration.nix
        ];
      };
    };

    # Standalone home-manager configuration entrypoint
    # Available through 'home-manager --flake .#your-username@your-hostname'
    homeConfigurations = {
      "tal@tal-laptop" = home-manager.lib.homeManagerConfiguration {
        pkgs = pkgsFor "x86_64-linux";
        extraSpecialArgs = {
          inherit inputs outputs;
          pkgsUnstable = pkgsUnstableFor "x86_64-linux";
        };
        modules = [./hosts/tal-laptop/home.nix];
      };
      "tal@tal-pc" = home-manager.lib.homeManagerConfiguration {
        pkgs = pkgsFor "x86_64-linux";
        extraSpecialArgs = {
          inherit inputs outputs;
          pkgsUnstable = pkgsUnstableFor "x86_64-linux";
        };
        modules = [
          ./hosts/tal-pc/home.nix
        ];
      };
    };
  };
}
