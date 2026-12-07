{
  description = "A nix-wrapper-modules neovim configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    wrappers = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    wrappers,
    treefmt-nix,
  }: let
    inherit (nixpkgs) lib;

    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];

    forAllSystems = f:
      lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

    wrapperModules = {
      neovim = ./module.nix;
      default = ./module.nix;
    };

    wrappedModules =
      lib.mapAttrs (_: m: (wrappers.lib.evalModule m).config) wrapperModules;

    treefmtEval = pkgs:
      treefmt-nix.lib.evalModule pkgs {
        projectRootFile = "flake.nix";
        programs.alejandra.enable = true;
        programs.deadnix.enable = true;
        programs.statix.enable = true;
        programs.stylua.enable = true;
      };
  in {
    inherit wrapperModules;
    wrappers = wrappedModules;

    packages = forAllSystems (pkgs: let
      nvim = wrappedModules.default.wrap {inherit pkgs;};
    in {
      neovim = nvim;
      default = nvim;
    });

    formatter = forAllSystems (pkgs: (treefmtEval pkgs).config.build.wrapper);

    checks = forAllSystems (pkgs: {
      treefmt = (treefmtEval pkgs).config.build.check self;
      neovim =
        pkgs.runCommand "neovim-check" {}
        # bash
        ''
          export HOME=$(mktemp -d)
          ${self.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/nvim --headless -c "luafile ${./tests/neovim.lua}"
          touch "$out"
        '';
    });

    devShells = forAllSystems (pkgs: {
      default = pkgs.mkShell {
        packages = [
          self.packages.${pkgs.stdenv.hostPlatform.system}.default
        ];
      };
    });
  };
}
