{config, ...}: let
  iconTheme = config.gtk.iconTheme;
in {
  services.mako = {
    enable = true;
    settings.icon-path = "${iconTheme.package}/share/icons/${iconTheme.name}";
  };
}
