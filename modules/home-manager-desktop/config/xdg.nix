{pkgs, ...}: let
  handler = "focus-browser.desktop";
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
}
