{pkgs, ...}: let
  handler = "zen.desktop";
  mimes = import ../../../lib/xdg-mimes.nix;
in {
  xdg.mimeApps = {
    enable = true;
    defaultApplications =
      pkgs.lib.genAttrs mimes (_: handler)
      // {
        "inode/directory" = "pcmanfm.desktop";
      };
    associations.added =
      pkgs.lib.genAttrs mimes (_: [handler])
      // {
        "application/octet-stream" = ["neovide.desktop"];
        "inode/directory" = ["pcmanfm.desktop"];
      };
  };

  xdg.desktopEntries.zen = {
    name = "Zen Browser";
    exec = "/run/current-system/sw/bin/focus-browser %U";
    icon = "zen";
    type = "Application";
    categories = ["Network" "WebBrowser"];
    mimeType =
      mimes
      ++ [
        "text/xml"
        "application/x-xpinstall"
        "application/pdf"
        "application/json"
      ];
    startupNotify = true;
    settings = {
      StartupWMClass = "zen-alpha";
    };
    terminal = false;
    actions = {
      new-window = {
        name = "Open a New Window";
        exec = "/run/current-system/sw/bin/focus-browser %u";
      };
      new-private-window = {
        name = "Open a New Private Window";
        exec = "/run/current-system/sw/bin/focus-browser --private-window %u";
      };
      profilemanager = {
        name = "Open the Profile Manager";
        exec = "/run/current-system/sw/bin/focus-browser --ProfileManager %u";
      };
    };
  };
}
