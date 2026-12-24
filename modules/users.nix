{ ... }:

{
  flake.modules.nixos.users = { pkgs, ... }: {
    # No declarative password on purpose: a temporary initialPassword is
    # added at install time and removed afterwards.
    users.users.nic = {
      isNormalUser = true;
      description = "nic";
      # initialPassword = "test";
      createHome = true;
      extraGroups = [
        "networkmanager"
        "wheel"
        "dialout"
      ];
      shell = pkgs.zsh;
    };

    programs.zsh.enable = true;
  };
}
