{
  defaultUser,
  lib,
  pkgs,
  ...
}: let
  kanshiSession = pkgs.writeShellApplication {
    name = "kanshi-session";

    runtimeInputs = [pkgs.kanshi];

    text = ''
      tries=0
      while [ "$tries" -lt 100 ]; do
        for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
          [ -S "$socket" ] || continue
          export WAYLAND_DISPLAY=''${socket##*/}
          exec kanshi
        done
        tries=$((tries + 1))
        sleep 0.1
      done
      echo "kanshi-session: no Wayland socket" >&2
      exit 1
    '';
  };
in {
  home-manager.users."${defaultUser}" = {
    services.kanshi.enable = true;

    systemd.user.services.kanshi = {
      Unit = {
        ConditionEnvironment = lib.mkForce [];
        StartLimitBurst = 3;
        StartLimitIntervalSec = 60;
      };
      Service = {
        ExecStart = lib.mkForce "${kanshiSession}/bin/kanshi-session";
        Restart = lib.mkForce "on-failure";
        RestartSec = 2;
      };
    };

    xdg.configFile."kanshi/config".text = ''
      profile undocked {
          output "eDP-1" mode "2560x1600" position 0,0
      }

      profile docked {
          output "Dell Inc. DELL U4021QW *" mode "5120x2160@60" position 0,0
          output "eDP-1" mode "2560x1600" position 0,2160
      }

      profile docked-philips {
          output "Philips Consumer Electronics Company PHL34E1C5600 *" mode preferred position 0,0
          output "eDP-1" mode "2560x1600" position 440,1440
      }

      profile docked-other {
          output "eDP-1" mode "2560x1600" position 0,2160
          output "*" mode preferred position 0,0
      }
    '';
  };
}
