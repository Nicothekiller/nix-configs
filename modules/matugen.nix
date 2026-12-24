{ ... }:

{
  flake.modules.nixos.matugen = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      matugen
    ];
  };

  flake.modules.homeManager.matugen = { ... }: {
    xdg.configFile."matugen" = {
      source = ../dotfiles/matugen;
      recursive = true;
    };
  };
}
