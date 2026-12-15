{
  pkgs,
  lib,
  ...
}: let
  rules = import ./rules.nix {inherit pkgs lib;};

  mkAgent = _: agent: ''
    ---
    description: ${agent.description}
    mode: subagent
    temperature: 0.1
    permissions:
      - action: subagent
        resource: "*"
        effect: deny
    ---

    ${agent.body}
  '';
in {
  programs.opencode = {
    enable = true;
    cli = {
      animations = true;
      diffs.wrap = "word";
      keybinds."prompt.paste" = ["ctrl+v" "ctrl+shift+v"];
      session = {
        sidebar = "auto";
        scrollbar = false;
        thinking = "hide";
      };
      theme = {
        name = "stylix";
        mode = "system";
      };
    };
    tui = lib.mkForce {};
    enableMcpIntegration = true;
    settings = {
      lsp = true;
      permission = {
        bash =
          {"*" = "ask";}
          // lib.genAttrs rules.bashAsk (_: "ask")
          // lib.genAttrs rules.bashAllow (_: "allow");
        external_directory = {
          "/nix/store/*" = "allow";
        };
        edit = "deny";
        write = "deny";
      };
      plugins = [
        "@dietrichgebert/ponytail"
        "github:ayghri/i-have-adhd"
      ];
    };
    context = rules.opencode;
    skills = rules.skills;
    agents = lib.mapAttrs mkAgent rules.agents;
  };
  xdg.configFile."opencode/plugins/reviewers.js".source = ./reviewers.js;
  xdg.configFile."opencode/.i-have-adhd-always".text = "";
}
