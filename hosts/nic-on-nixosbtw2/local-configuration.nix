{ pkgs, ... }:
{
  networking.hostName = "nic-on-nixosbtw2";

  nixpkgs.config.cudaSupport = true;
  nix.settings = {
    substituters = [ "https://cache.nixos-cuda.org" ];
    trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware.graphics.enable = true;
  services.xserver.videoDrivers = [
    "modesetting"
    "nvidia"
  ];
  # The default hardware.nvidia.package tracks the stable driver, not latest.
  hardware.nvidia.open = true;
  hardware.nvidia.modesetting.enable = true;
  hardware.nvidia.powerManagement.enable = true;
  # PRIME offload: Intel drives the laptop panel, NVIDIA renders on
  # demand. allowExternalGpu enables reverse PRIME so the HDMI port
  # wired to the dGPU keeps working.
  # Bus IDs are host-specific by design and stable across reboots.
  hardware.nvidia.prime = {
    offload.enable = true;
    offload.enableOffloadCmd = true;
    allowExternalGpu = true;
    intelBusId = "PCI:0:0:2:0";
    nvidiaBusId = "PCI:1:0:0";
  };
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
    libva-vdpau-driver
  ];

  fileSystems."/".options = [ "compress=lzo" ];

  systemd.services.greetd.environment.HYPR_NO_HW_CURSORS = "1";
  environment.sessionVariables.HYPR_NO_HW_CURSORS = "1";

  home-manager.users.nic.home.sessionVariables = {
    HYPR_MONITOR_SCALE = "1.25";
    # GBM_BACKEND, HYPR_NO_HW_CURSORS, and WLR_NO_HARDWARE_CURSORS without
    # nvidia-vaapi-driver are intentional: HDMI is wired to the dGPU
    # and Intel handles decode.
    HYPR_NO_HW_CURSORS = "1";
    WLR_NO_HARDWARE_CURSORS = "1";
    GBM_BACKEND = "nvidia-drm";
    # Intel video decode to match intel-media-driver above.
    LIBVA_DRIVER_NAME = "iHD";
  };
}
