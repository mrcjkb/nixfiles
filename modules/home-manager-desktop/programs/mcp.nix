{pkgs, ...}: let
  direnv = pkgs.lib.getExe pkgs.direnv;
  serena-project = pkgs.writeShellScriptBin "serena-project" ''
    serena=$(command -v serena)
    if [ -z "$serena" ]; then
      echo "serena: not found on PATH" >&2
      exit 1
    fi
    if ! ${direnv} exec "$(pwd)" ${pkgs.coreutils}/bin/true >/dev/null 2>&1; then
      [ -d "$HOME/.local/state" ] &&
        echo "$(pwd): direnv not allowed or failed; using service PATH" \
          >> "$HOME/.local/state/serena-project.log"
      exec "$serena" "$@"
    fi
    export DIRENV_LOG_FORMAT=
    exec ${direnv} exec "$(pwd)" "$serena" "$@"
  '';
in {
  programs.mcp = let
    inherit (pkgs) lib haskellPackages fetchFromGitHub;

    hoogle-mcp-src = fetchFromGitHub {
      owner = "jaredramirez";
      repo = "hoogle-mcp";
      rev = "2fb63b11f4cf9c4fc9d3c3af347712c3146877a9";
      hash = "sha256-Hg3atjs1mgs89jBSuZlBi76Hnq9hfoixejvcTZA7OvM=";
      postFetch = ''
        substituteInPlace "$out/hoogle-mcp.cabal" \
          --replace-fail 'cabal-version: 3.14' 'cabal-version: 3.0'
      '';
    };
    hoogle-mcp =
      (
        haskellPackages.callCabal2nix "hoogle-mcp" hoogle-mcp-src {}
      ).overrideAttrs (attrs:
        lib.recursiveUpdate attrs {
          meta.mainProgram = "hoogle-mcp";
        });
  in {
    enable = true;
    servers = {
      hoogle = {
        enabled = true;
        command = pkgs.lib.getExe hoogle-mcp;
      };
      serena = {
        enabled = true;
        command = pkgs.lib.getExe serena-project;
        args = [
          "start-mcp-server"
          "--agent-interface"
          "repl"
          "--context"
          "ide"
          "--project"
          "."
          "--enable-web-dashboard"
          "false"
          "--open-web-dashboard"
          "false"
        ];
      };
    };
  };
}
