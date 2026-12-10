{ ... }:

{
  flake.modules.nixos.ssh = {
    # No Nix-level hardening: the port is only open in the firewalld home
    # zone. Do not add openFirewall (it targets networking.firewall,
    # which is disabled in modules/network.nix).
    services.openssh.enable = true;
  };
}
