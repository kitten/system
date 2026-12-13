{
  nixConfig = {
    experimental-features = [ "nix-command" "flakes" ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    git-porter = {
      url = "github:kitten/git-porter/v0.2.0";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    linn = {
      url = "github:kitten/linn/v0.4.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-utils.url = "github:numtide/flake-utils";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    system-nvim = {
      url = "github:kitten/system-nvim";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
      };
    };

    yeetmouse = {
      url = "github:kitten/yeetmouse/@kitten/fix/nix-build-gui-config-changes?dir=nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    android-sdk = {
      url = "github:tadfisher/android-nixpkgs/stable";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
      };
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    tangled = {
      url = "git+https://tangled.org/@tangled.org/core?ref=v1.16.1-alpha";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pinentry-touchid = {
      url = "github:kitten/pinentry-touchid/v0.1.6";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
      };
    };
  };

  outputs = inputs @ { self, ... }: let
    inherit (inputs.nixpkgs) lib;
    inherit (import ./lib/system.nix inputs) mkSystem;
    eachSystem = lib.genAttrs ["aarch64-darwin" "aarch64-linux" "x86_64-darwin" "x86_64-linux"];
    overlays = [
      self.overlays.default
      self.overlays.lix
      inputs.linn.overlays.default
      inputs.android-sdk.overlays.default
      (final: _: let
        inherit (final.stdenv.hostPlatform) system;
      in {
        zen-browser = inputs.zen-browser.packages.${system}.beta;
        pinentry-touchid = inputs.pinentry-touchid.packages.${system}.default;
      })
    ];
  in {
    darwinConfigurations."sprite" = mkSystem {
      inherit overlays;
      system = "aarch64-darwin";
      hostname = "sprite";
    };

    darwinConfigurations."fanta" = mkSystem {
      inherit overlays;
      system = "aarch64-darwin";
      hostname = "fanta";
    };

    darwinConfigurations."irnbru" = mkSystem {
      inherit overlays;
      system = "aarch64-darwin";
      hostname = "irnbru";
    };

    darwinConfigurations."sodacream" = mkSystem {
      inherit overlays;
      system = "aarch64-darwin";
      hostname = "sodacream";
    };

    nixosConfigurations."pepper" = mkSystem {
      inherit overlays;
      system = "x86_64-linux";
      hostname = "pepper";
    };

    nixosConfigurations."cola" = mkSystem {
      inherit overlays;
      system = "x86_64-linux";
      hostname = "cola";
    };

    nixosConfigurations."ramune" = mkSystem {
      inherit overlays;
      system = "aarch64-linux";
      hostname = "ramune";
    };

    overlays = {
      default = import ./lib/pkgs;
      lix = import ./lib/lix-overlay.nix;
    };

    packages = eachSystem (system: let
      pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ self.overlays.default self.overlays.lix ];
      };
    in {
      inherit (inputs.agenix.packages.${system}) agenix;
      inherit (inputs.darwin.packages.${system}) darwin-rebuild;
    } // {
      inherit (pkgs)
        git-ssh-access
        pinentry-touchid
        steamworks-sdk-redist
        systemd-transparent-udp-forwarderd
        force-bind;
    });

    apps = eachSystem (system: import ./lib/apps {
      inherit lib;
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    });
  };
}
