{ ... }:

{
  flake.modules.homeManager.desktop-theme =
    { config, ... }:
    let
      qtctConfig = dir: ''
        [Appearance]
        color_scheme_path=${config.xdg.configHome}/${dir}/colors/matugen.conf
        custom_palette=true
        icon_theme=breeze-dark
        standard_dialogs=default
        style=Breeze

        [Fonts]
        fixed="JetBrainsMono Nerd Font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
        general="Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
      '';
    in
    {
      qt = {
        enable = true;
        platformTheme.name = "qtct";
        style.name = "breeze";
      };

      home.sessionVariables.QT_QPA_PLATFORMTHEME_QT6 = "qt6ct";

      xdg.configFile."qt6ct/qt6ct.conf".text = qtctConfig "qt6ct";
      xdg.configFile."qt5ct/qt5ct.conf".text = qtctConfig "qt5ct";
    };
}
