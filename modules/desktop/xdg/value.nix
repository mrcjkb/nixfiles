{pkgs, ...}: let
  mimes = import ../../../lib/xdg-mimes.nix;
  focusBrowser = pkgs.writeShellApplication {
    name = "focus-browser";
    runtimeInputs = [
      pkgs.util-linux
      pkgs.river-rhine-haskellPackages.river-rhine
    ];
    text = ''
      setsid zen "$@" >/dev/null 2>&1 &
      rhinectl focus-app zen || true
    '';
  };
in {
  environment.systemPackages = [
    focusBrowser
    (pkgs.makeDesktopItem {
      name = "focus-browser";
      desktopName = "Focus Browser";
      exec = "${focusBrowser}/bin/focus-browser %U";
      mimeTypes = mimes;
    })
  ];
}
