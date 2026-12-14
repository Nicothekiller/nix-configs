{ lib, ... }:

{
  flake.modules.nixos.boot = { pkgs, ... }: {
    boot.loader.systemd-boot.enable = true;
    boot.loader.timeout = 0;
    boot.loader.efi.canTouchEfiVariables = true;
    # Explicit on purpose so it is easy to change later; mkDefault lets
    # hosts pin their own kernel, see flake.nix.
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages;
  };
}
