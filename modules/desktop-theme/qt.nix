{ ... }:

{
  flake.modules.homeManager.desktop-theme = {
    qt = {
      enable = true;
      platformTheme.name = "kde";
      style.name = "breeze";
    };
  };
}
