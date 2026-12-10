{ ... }:

{
  flake.modules.nixos.gaming = { pkgs, ... }: {
    # The steam module enables hardware.graphics.enable32Bit and
    # hardware.steam-hardware.enable automatically; do not set them here.
    programs.steam.enable = true;
    programs.steam.extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
}
