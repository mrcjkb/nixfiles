{config, ...}: let
  iconTheme = config.gtk.iconTheme;
in {
  services.mako = {
    enable = true;
    settings = {
      height = 200;
      icon-path = "${iconTheme.package}/share/icons/${iconTheme.name}";
    };
  };
}
