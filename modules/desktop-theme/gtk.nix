{ ... }:

{
  flake.modules.homeManager.desktop-theme = { pkgs, ... }: {
    gtk = {
      enable = true;
      theme = {
        name = "adw-gtk3-dark";
        package = pkgs.adw-gtk3;
      };
      iconTheme = {
        name = "breeze-dark";
        package = pkgs.kdePackages.breeze-icons;
      };
      font = {
        name = "Noto Sans";
        size = 10;
      };
      gtk3 = {
        extraConfig.gtk-application-prefer-dark-theme = true;
        extraCss = "@import url('colors.css');";
      };
      gtk4 = {
        extraConfig.gtk-application-prefer-dark-theme = true;
        extraCss = "@import url('colors.css');";
      };
    };

    dconf.settings."org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      gtk-theme = "adw-gtk3-dark";
      icon-theme = "breeze-dark";
    };
  };
}
