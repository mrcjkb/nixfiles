{inputs, ...}: {
  nixos.modules.river-rhine = {
    config,
    lib,
    pkgs,
    defaultUser,
    ...
  }: let
    xkb = config.programs.river-rhine.xkb;

    regisseurConfig = pkgs.runCommand "regisseur-config.dhall" {} ''
      defaults=$(${config.programs.regisseur.package}/bin/regisseur --print-default-config)
      cat > $out <<EOF
      let defaults = $defaults in
      defaults //
        { theme =
            defaults.theme
              // { font = Some "JetBrains Mono Nerd Font Mono" }
        , browser = Some "firefox"
        , searchEngines =
            [ { name = "hoogle.ners"
              , url = "https://hoogle.ners.ch/?hoogle="
              }
            , { name = "hoogle.ida"
              , url = "https://hoogle.digital-autonomy.institute/?hoogle="
              }
            ]
        , customModes =
            [ { name = "power"
              , entries =
                  [ { label = "Shutdown", command = "systemctl poweroff" }
                  , { label = "Reboot", command = "systemctl reboot" }
                  , { label = "Hibernate", command = "systemctl hibernate" }
                  ]
              }
            ]
        }
      EOF
    '';
  in {
    options.programs.river-rhine.xkb = {
      layout = lib.mkOption {
        type = lib.types.str;
        default = "us";
        description = "XKB keyboard layout exported to the session.";
      };
      variant = lib.mkOption {
        type = lib.types.str;
        default = "altgr-intl";
        description = "XKB keyboard variant exported to the session.";
      };
      options = lib.mkOption {
        type = lib.types.str;
        default = "caps:escape";
        description = "XKB keyboard options exported to the session.";
      };
    };

    imports = [inputs.river-rhine.nixosModules.default];

    config = {
      environment.systemPackages = [
        (pkgs.writeShellApplication {
          name = "river-rhine-reload";
          runtimeInputs = [
            pkgs.procps
            pkgs.socat
            pkgs.util-linux
            config.programs.rhinebar.package
          ];
          text = ''
            socket="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/river-rhine/control.sock"
            if [ "''${1:-}" != "--bar" ]; then
              printf 'reload\n' | socat - UNIX-CONNECT:"$socket"
            fi
            pkill -x rhinebar-config || true
            setsid rhinebar-config >/tmp/rhinebar.log 2>&1 </dev/null &
          '';
        })
        (pkgs.writeShellApplication {
          name = "gammastep-session";
          runtimeInputs = [pkgs.procps pkgs.gammastep];
          text = ''
            pkill -x gammastep || true
            exec gammastep -l geoclue2
          '';
        })
      ];

      programs = {
        river-rhine = {
          enable = true;
          haskellPackages = pkgs.river-rhine-haskellPackages;
          package = pkgs.river-rhine-config;
          session.extraCommands = ''
            export GTK_CSD=0
            export XKB_DEFAULT_LAYOUT=${lib.escapeShellArg xkb.layout}
            export XKB_DEFAULT_VARIANT=${lib.escapeShellArg xkb.variant}
            export XKB_DEFAULT_OPTIONS=${lib.escapeShellArg xkb.options}
          '';
          session.extraPackages = with pkgs; [grim slurp satty wtype wlr-randr wdisplays];
        };
        rhinebar = {
          enable = true;
          haskellPackages = pkgs.river-rhine-haskellPackages;
          package = pkgs.rhinebar-config;
        };
        regisseur = {
          enable = true;
          haskellPackages = pkgs.river-rhine-haskellPackages;
          config = regisseurConfig;
        };
      };

      systemd.services."concierge-sleep-${defaultUser}" = {
        description = "Lock the session with concierge before sleep";
        before = ["sleep.target"];
        wantedBy = ["sleep.target"];
        serviceConfig.Type = "oneshot";
        script = "${config.systemd.package}/bin/systemctl start concierge-${defaultUser}.service";
      };

      services = {
        concierge = {
          enable = true;
          haskellPackages = pkgs.river-rhine-haskellPackages;
          users = [defaultUser];
        };
        crieur = {
          enable = true;
          haskellPackages = pkgs.river-rhine-haskellPackages;
        };
        displayManager.defaultSession = "river-rhine";
      };
    };
  };
}
