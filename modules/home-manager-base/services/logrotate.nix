{
  config,
  pkgs,
  lib,
  ...
}: let
  configFile = "${config.xdg.configHome}/logrotate/user-logs.conf";
  stateDir = "${config.xdg.stateHome}/logrotate";
  logFiles = [
    "${config.xdg.stateHome}/nvim/logs/*.log"
    "${config.xdg.stateHome}/nvim/*.log"
    "${config.xdg.cacheHome}/lua-language-server/log/*.log"
    "${config.xdg.cacheHome}/cabal/logs/build.log"
  ];
in {
  xdg.configFile."logrotate/user-logs.conf".text = ''
    ${lib.concatMapStringsSep " " (path: "\"${path}\"") logFiles} {
      size 10M
      rotate 3
      compress
      missingok
      notifempty
      copytruncate
    }
  '';

  systemd.user.services.user-logs-logrotate = {
    Unit.Description = "Rotate user log files";
    Service = {
      Type = "oneshot";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${stateDir}";
      ExecStart = lib.concatStringsSep " " [
        (lib.getExe pkgs.logrotate)
        "--state"
        "${stateDir}/status"
        configFile
      ];
    };
  };

  systemd.user.timers.user-logs-logrotate = {
    Unit.Description = "Hourly user log rotation";
    Timer = {
      OnCalendar = "hourly";
      Persistent = true;
      Unit = "user-logs-logrotate.service";
    };
    Install.WantedBy = ["timers.target"];
  };
}
