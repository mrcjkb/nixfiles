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
  programs.mcp.servers.serena = {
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
}
