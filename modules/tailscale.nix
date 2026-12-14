{ lib, ... }:

{
  flake.modules.nixos.tailscale = {
    # Declarative authKeyFile, useRoutingFeatures, and openFirewall are
    # intentionally unused: no secrets in the repo, no routing features,
    # and openFirewall targets the disabled NixOS firewall. Run
    # `tailscale up` manually.
    services.tailscale.enable = true;
    systemd.services.tailscaled = {
      # Override NixOS's network-online.target / NetworkManager-wait-online
      # dependencies to match upstream tailscaled.service; tailscaled tracks
      # interface changes dynamically via netlink.
      after = lib.mkForce [
        "network-pre.target"
        "NetworkManager.service"
        "systemd-resolved.service"
      ];
      wants = lib.mkForce [ "network-pre.target" ];
      serviceConfig.Environment = [
        "TS_DEBUG_FIREWALL_MODE=nftables"
      ];
    };
  };
}
