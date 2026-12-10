{ ... }:

{
  flake.modules.nixos.tailscale = {
    # Declarative authKeyFile, useRoutingFeatures, and openFirewall are
    # intentionally unused: no secrets in the repo, no routing features,
    # and openFirewall targets the disabled NixOS firewall. Run
    # `tailscale up` manually.
    services.tailscale.enable = true;
    systemd.services.tailscaled.serviceConfig.Environment = [
      "TS_DEBUG_FIREWALL_MODE=nftables"
    ];
    systemd.network.wait-online.enable = false;
    boot.initrd.systemd.network.wait-online.enable = false;
  };
}
