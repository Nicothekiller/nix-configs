{ ... }:

{
  flake.modules.nixos.hyprland = { pkgs, ... }: {
    programs.hyprland = {
      enable = true;
      withUWSM = true;
    };
    xdg.portal = {
      enable = true;
      extraPortals = with pkgs; [
        luciole
        xdg-desktop-portal-gtk
        xdg-desktop-portal-hyprland
      ];
      config.common = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [
          "luciole"
          "gtk"
        ];
      };
      xdgOpenUsePortal = true;
    };
    environment.sessionVariables.NIXOS_OZONE_WL = "1";
  };

  flake.modules.homeManager.hyprland = { ... }: {
    xdg.configFile."hypr/hyprland.lua".source = ../dotfiles/hypr/hyprland.lua;
    xdg.configFile."hypr/binds.lua".source = ../dotfiles/hypr/binds.lua;
    xdg.configFile."hypr/windowrules.lua".source = ../dotfiles/hypr/windowrules.lua;

    xdg.configFile."wallpapers" = {
      source = ../dotfiles/backgrounds;
      recursive = true;
    };
  };
}
