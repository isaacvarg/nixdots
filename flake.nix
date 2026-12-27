{
  description = "NixOS Configuration";

  # for nimtide cache, let system know before builds
  # so it is utilized
  nixConfig = {
    extra-substituters = [
      "https://cache.numtide.com"
    ];

    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    strata = {
      url = "github:lgse/strata";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lazyvim.url = "github:pfassina/lazyvim-nix";

    llm-agents.url = "github:numtide/llm-agents.nix";

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    skwd-wall = {
      url = "github:liixini/skwd-wall/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hermes-agent.url = "github:NousResearch/hermes-agent";

    tomecraft.url = "github:isaacvarg/tomecraft";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    microvm = {
      url = "github:microvm-nix/microvm.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  
  outputs = { 
    self,
    nixpkgs,
    disko,
    home-manager,
    hermes-agent,
    lazyvim,
    llm-agents,
    microvm,
    nix-flatpak,
    skwd-wall,
    sops-nix,
    strata,
    tomecraft,
    ...
    }:
    let
      cortadoReady = (import ./systems/cortado/settings.nix).tailnetIPv4 != null
        && builtins.pathExists ./secrets/cortado.yaml;
    in {

    # latte system == home computer
    nixosConfigurations.latte = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit skwd-wall strata; };

      modules = [
        ./systems/latte

        home-manager.nixosModules.home-manager
        nix-flatpak.nixosModules.nix-flatpak
        sops-nix.nixosModules.sops

        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
	        home-manager.extraSpecialArgs = {
		        inherit lazyvim llm-agents nix-flatpak strata tomecraft;
	        };

          home-manager.users.isaac = {
            imports = [
              ./users/isaac.nix
              ./bundles/home/common.nix
              ./bundles/home/desktop.nix
              ./bundles/home/development.nix
              ./bundles/home/productivity.nix
            ];
            my.ssh.onePasswordKeys = [ "nixos#latte" ];
            wayland.windowManager.hyprland.extraConfig = ''
              hl.monitor({
                output   = "desc:Acer Technologies XZ322QU V3 24260EEA23W01",
                mode     = "2560x1440@165",
                position = "0x0",
                scale    = 1,
                bitdepth = 10,
              })
            '';
          };
        }
      ];
    };


    # oolong system == work computer
    nixosConfigurations.oolong = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit skwd-wall strata; };

      modules = [
        ./systems/oolong

        home-manager.nixosModules.home-manager
        nix-flatpak.nixosModules.nix-flatpak

        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
	        home-manager.extraSpecialArgs = {
		        inherit lazyvim llm-agents nix-flatpak strata tomecraft;
	        };

          home-manager.users.isaac = {
            imports = [
              ./users/isaac.nix
              ./bundles/home/common.nix
              ./bundles/home/desktop.nix
              ./bundles/home/development.nix
              ./bundles/home/productivity.nix
            ];
            my.ssh.onePasswordKeys = [ "nixos#oolong" ];
            wayland.windowManager.hyprland.extraConfig = ''
              hl.monitor({
                output   = "desc:LG Electronics LG HDR QHD 204NTSU89326",
                mode     = "2560x1440@75",
                position = "0x0",
                scale    = 1,
                bitdepth = 10,
              })
              hl.monitor({
                output   = "desc:LG Electronics LG HDR QHD 112NTEPBX140",
                mode     = "2560x1440@75",
                position = "0x1440",
                scale    = 1,
                bitdepth = 10,
              })
            '';
          };
        }
      ];
    };

  # matcha system == htpc
  nixosConfigurations.matcha = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit skwd-wall strata; };

    modules = [
      ./systems/matcha
      home-manager.nixosModules.home-manager
      nix-flatpak.nixosModules.nix-flatpak
      sops-nix.nixosModules.sops
      {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "backup";
        home-manager.extraSpecialArgs = { inherit lazyvim llm-agents nix-flatpak strata; };
  
        home-manager.users.isaac.imports = [
          ./users/isaac.nix
          ./bundles/home/common.nix
        ];
      }
    ];
  };

  # yerba-mate system == small server, runs hermes agent
  nixosConfigurations.yerba-mate = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit hermes-agent; };

    modules = [
      ./systems/yerba-mate
      disko.nixosModules.disko
      home-manager.nixosModules.home-manager
      sops-nix.nixosModules.sops
      {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "backup";
        home-manager.extraSpecialArgs = { inherit lazyvim; };

        home-manager.users.isaac.imports = [
          ./users/isaac.nix
          ./bundles/home/common.nix
          ./bundles/home/server.nix
        ];
      }
    ];
  };

  nixosConfigurations.cortado-bootstrap = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [ ./systems/cortado/bootstrap.nix ];
  };

  nixosConfigurations.${if cortadoReady then "cortado" else null} = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [ ./systems/cortado sops-nix.nixosModules.sops ];
  };

  # mocha system == vps
  nixosConfigurations.mocha = nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = { inherit hermes-agent; };

    modules = [
      ./systems/mocha
      disko.nixosModules.disko
      microvm.nixosModules.host
      home-manager.nixosModules.home-manager
      sops-nix.nixosModules.sops
      {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "backup";
        home-manager.extraSpecialArgs = { inherit lazyvim; };

        home-manager.users.isaac.imports = [
          ./users/isaac.nix
          ./bundles/home/common.nix
          ./bundles/home/server.nix
        ];
      }
    ];
  };

  };
}
