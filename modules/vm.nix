{ lib, ... }:

{
  flake.modules.nixos.vm = {
    virtualisation.vmVariant = {
      virtualisation = {
        memorySize = 4096;
        cores = 4;
        diskSize = 8192;
        graphics = true;
        qemu.options = [
          "-vga none"
          "-device virtio-vga-gl,edid=on,xres=1920,yres=1080"
          "-display gtk,gl=on,zoom-to-fit=on"
          "-device virtio-tablet-pci"
          "-device intel-hda"
          "-device hda-duplex"
        ];
      };

      # Override host-specific GPU/NVIDIA settings (e.g. nic-on-nixosbtw2) so
      # the VM uses QEMU's virtio-gpu cleanly.
      services.xserver.videoDrivers = lib.mkForce [ "modesetting" ];
      hardware.nvidia.prime.offload.enable = lib.mkForce false;
      hardware.nvidia.prime.allowExternalGpu = lib.mkForce false;
      hardware.nvidia.powerManagement.enable = lib.mkForce false;

      # Aquamarine (Hyprland) DRM modifiers on virtio-gpu/virgl cause flashing
      # and corrupted scanout regions; pass these to both greetd and user sessions.
      systemd.services.greetd.environment = {
        AQ_NO_MODIFIERS = "1";
        HYPR_NO_HW_CURSORS = "1";
        WLR_RENDERER_ALLOW_SOFTWARE = "1";
      };

      environment.sessionVariables = {
        AQ_NO_MODIFIERS = "1";
        HYPR_NO_HW_CURSORS = "1";
        WLR_RENDERER_ALLOW_SOFTWARE = "1";
      };

      home-manager.users.nic.home.sessionVariables = {
        HYPR_MONITOR_SCALE = lib.mkForce "1";
        AQ_NO_MODIFIERS = lib.mkForce "1";
        HYPR_NO_HW_CURSORS = lib.mkForce "1";
        GBM_BACKEND = lib.mkForce "dri";
      };
    };
  };
}
