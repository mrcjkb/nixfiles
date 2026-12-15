{
  config,
  pkgs,
  lib,
  ...
}: let
  rules = import ./rules.nix {inherit pkgs lib;};

  watchdogFile = (pkgs.formats.yaml {}).generate "omp-watchdog.yml" {
    advisors = map (advisor:
      {
        scope = "main";
        reviewMode = "turn";
      }
      // advisor) [
      {
        name = "rules-reviewer";
        instructions = ''
          Focus: check the primary agent's work live against the project RULES below.
          Flag only concrete violations of an explicit RULE in current code, citing
          the rule, location, and fix. Stay silent when the work follows the rules.

          RULES:
          ${rules.omp}
        '';
      }
      {
        name = "ponytail-reviewer";
        instructions = "@skills/ponytail-review/SKILL.md";
      }
      {
        name = "srp-reviewer";
        instructions = ''
          Focus: Single Responsibility Principle violations only. Flag a unit
          (function, class, module) only when it has more than one reason to
          change or two or more distinct concerns; name the distinct concerns
          and the smallest split that separates them. If every unit has a single
          concern, stay silent.
        '';
      }
    ];
  };

  settings = {
    tools.approvalMode = "write";
    python.interpreter = "${pkgs.python3}/bin/python3";
    advisor.enabled = true;
    advisor.continueSeverity = "blocker";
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
      ".omp/agent/WATCHDOG.yml".source = watchdogFile;
      ".omp/agent/skills/ponytail-review/SKILL.md".source = ./skills/ponytail-review/SKILL.md;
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
