{ ... }:

{
  flake.modules.nixos.desktop-theme = { pkgs, ... }: {
    programs.dconf.enable = true;

    environment.systemPackages = with pkgs; [
      adwaita-icon-theme
      adw-gtk3
      glib
      hicolor-icon-theme
      kdePackages.kconfig
      kdePackages.kservice
    ];
  };
}
