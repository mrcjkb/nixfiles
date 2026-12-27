{
  pkgs,
  lib,
  ...
}: let
  penpot-mcp = pkgs.callPackage ./package.nix {};
in {
  home.packages = [penpot-mcp];

  programs.mcp.servers.penpot = {
    enabled = true;
    url = "http://localhost:4401/mcp";
  };

  systemd.user.services.penpot-mcp = {
    Unit.Description = "Penpot MCP server and plugin server";
    Service = {
      ExecStart = lib.getExe penpot-mcp;
      Restart = "on-failure";
    };
    Install.WantedBy = ["default.target"];
  };
}
