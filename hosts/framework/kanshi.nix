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

  centerBuiltin = pkgs.writeShellApplication {
    name = "kanshi-center-builtin";
    runtimeInputs = [pkgs.jq pkgs.wlr-randr];
    text = ''
      if ! read -r external external_x external_y internal_x internal_y < <(
        wlr-randr --json | jq -r '
          map(select(.enabled)) as $outputs
          | ($outputs | map(select(.name == "eDP-1")) | first) as $internal
          | ($outputs | map(select(.name != "eDP-1")) | first) as $external
          | select($internal != null and $external != null)
          | ($internal.modes | map(select(.current)) | first) as $im
          | ($external.modes | map(select(.current)) | first) as $em
          | (($im.width / ($internal.scale // 1)) | floor) as $iw
          | (($im.height / ($internal.scale // 1)) | floor) as $ih
          | (($em.width / ($external.scale // 1)) | floor) as $ew
          | (($em.height / ($external.scale // 1)) | floor) as $eh
          | if $ew >= $iw
            then [$external.name, 0, 0, ((($ew - $iw) / 2) | floor), $eh]
            else [$external.name, ((($iw - $ew) / 2) | floor), 0, 0, $eh]
            end
          | @tsv
        '
      ); then
        exit 0
      fi
      wlr-randr --output "$external" --pos "$external_x,$external_y"
      wlr-randr --output eDP-1 --pos "$internal_x,$internal_y"
    '';
  };
in {
  home-manager.users."${defaultUser}" = {
    home.packages = [centerBuiltin];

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
          output "eDP-1" mode "2560x1600" position 1280,2160
      }

      profile docked-philips {
          output "Philips Consumer Electronics Company PHL34E1C5600 *" mode preferred position 0,0
          output "eDP-1" mode "2560x1600" position 440,1440
      }

      profile docked-other {
          output "eDP-1" mode "2560x1600" position 0,2160
          output "*" mode preferred position 0,0
          exec ${centerBuiltin}/bin/kanshi-center-builtin
      }
    '';
  };
}
