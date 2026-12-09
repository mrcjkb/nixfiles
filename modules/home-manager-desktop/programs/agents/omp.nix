{
  config,
  pkgs,
  lib,
  ...
}: let
  rules = import ./rules.nix {inherit pkgs lib;};

  settings = {
    tools.approvalMode = "write";
    python.interpreter = "${pkgs.python3}/bin/python3";
    theme = {
      dark = "stylix";
      light = "stylix";
    };
    bash.patterns =
      map (match: {
        approval = "prompt";
        inherit match;
      })
      rules.bashAsk
      ++ map (match: {
        approval = "allow";
        inherit match;
      })
      rules.bashAllow;
  };
  settingsFile = (pkgs.formats.yaml {}).generate "omp-config.yml" settings;

  mcpServers = lib.filterAttrs (name: _: name != "serena") config.programs.mcp.servers;
  mcpFile = (pkgs.formats.json {}).generate "omp-mcp.json" {
    mcpServers = lib.mapAttrs (_: server:
      lib.hm.mcp.transformMcpServer {
        inherit server;
        extraTransforms = [lib.hm.mcp.addType];
        exclude = ["serverUrl"];
      })
    mcpServers;
  };

  themeFile = import ./stylix-theme.nix {
    inherit pkgs;
    palette = config.lib.stylix.colors.withHashtag;
  };

  mkAgent = name: agent: ''
    ---
    name: ${name}
    description: ${agent.description}
    tools: read, grep, glob, bash
    ---

    ${agent.body}
  '';
in {
  home.packages = [pkgs.omp];

  home.file =
    {
      ".omp/agent/RULES.md".text = rules.omp;
      ".omp/agent/skills/diataxis/SKILL.md".source = rules.skills.diataxis;
      ".omp/agent/skills/haskell-design/SKILL.md".text = rules.skills.haskell-design;
      ".omp/agent/mcp.json".source = mcpFile;
      ".omp/agent/themes/stylix.json".source = themeFile;
      ".omp/agent/extensions/reviewers.ts".source = ./extensions/reviewers.ts;
      ".omp/agent/extensions/opencode-bridge.ts".source = ./extensions/opencode-bridge.ts;
    }
    // lib.mapAttrs' (
      name: agent:
        lib.nameValuePair ".omp/agent/agents/${name}.md" {
          text = mkAgent name agent;
        }
    )
    rules.agents;

  home.sessionVariables.PI_CONFIG_FILES = "${settingsFile}";
}
