{
  inputs,
  lib,
  findModulesList,
  ...
}: {
  perSystem = {
    system,
    pkgs,
    ...
  }: let
    pre-commit-check = inputs.git-hooks.lib.${system}.run {
      src = ../.;
      hooks = {
        alejandra = {
          enable = true;
          excludes = [
            "overlays/river-rhine/rhinebar-config/default.nix"
            "overlays/river-rhine/river-rhine-config/default.nix"
          ];
        };
        cabal2nix = {
          enable = true;
          files = "^overlays/river-rhine/.*\\.cabal$";
        };
        editorconfig-checker = {
          enable = true;
          files = "^overlays/river-rhine/";
        };
        fourmolu = {
          enable = true;
          files = "^overlays/river-rhine/.*\\.hs$";
        };
        hlint = {
          enable = true;
          files = "^overlays/river-rhine/.*\\.hs$";
        };
        stylua = {
          enable = true;
          files = "^overlays/neovim/.*\\.lua$";
        };
        luacheck = {
          enable = true;
          files = "^overlays/neovim/.*\\.lua$";
        };
      };
    };

    shell = pkgs.mkShell {
      name = "nixfiles-devShell";
      buildInputs = with pkgs; [
        alejandra
        lua-language-server
        vim-language-server
        nil
      ];
      shellHook =
        pre-commit-check.shellHook
        + ''
          ln -fs ${pkgs.luarc-json} overlays/neovim/.luarc.json
        '';
    };
  in {
    _module.args.pkgs = import inputs.nixpkgs {
      inherit system;
      overlays = lib.flatten (map (path: import path {inherit lib inputs;}) (findModulesList ../overlays));
    };

    legacyPackages = pkgs;

    packages = {
      river-rhine-config = pkgs.river-rhine-config;
      rhinebar-config = pkgs.rhinebar-config;
      nvim = pkgs.nvim-pkg;
      nvim-dev = pkgs.nvim-dev;
      nvim-profile = pkgs.nvim-profile;
      nightly = pkgs.neovim-nightly;
      luarc-json = pkgs.luarc-json;
    };

    devShells = {
      default = shell;
    };

    checks = {
      inherit pre-commit-check;
    };

    formatter = let
      config = pre-commit-check.config;
      inherit (config) package configFile;
      script = ''
        ${pkgs.lib.getExe package} run --all-files --config ${configFile}
      '';
    in
      pkgs.writeShellScriptBin "pre-commit-run" script;
  };
}
