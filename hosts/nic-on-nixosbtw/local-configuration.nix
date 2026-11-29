{ pkgs, ... }:
{
  networking.hostName = "nic-on-nixosbtw";

  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware.graphics.enable = true;
  hardware.graphics.extraPackages = with pkgs; [ intel-media-driver ];

  home-manager.users.nic.home.sessionVariables = {
    HYPR_MONITOR_SCALE = "1";
  };
}
