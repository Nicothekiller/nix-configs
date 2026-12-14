{ ... }:

{
  flake.modules.nixos.network = {
    networking.networkmanager.enable = true;
    # Do not block boot (network-online.target) waiting for NetworkManager.
    systemd.services.NetworkManager-wait-online.enable = false;
    # firewall + firewalld + nftables is intentional: firewalld uses
    # nftables as its backend (it fails to build without the nftables
    # option) and provides dynamic interface/network zones for laptops,
    # so rules are managed at runtime via firewall-cmd, not via rebuilds.
    networking.firewall.enable = false;
    services.firewalld.enable = true;
    networking.nftables.enable = true;
    services.resolved.enable = true;
  };
}
