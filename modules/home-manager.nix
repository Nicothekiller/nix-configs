{ self, ... }:

{
  flake.modules.nixos.home-manager = {
    home-manager.useGlobalPkgs = true;
    home-manager.useUserPackages = true;
    home-manager.backupFileExtension = "hm-backup";

    home-manager.users.nic = {
      imports = builtins.attrValues self.modules.homeManager;

      home.username = "nic";
      home.homeDirectory = "/home/nic";
      # Skew with system.stateVersion = "25.11" is intentional, see
      # modules/system-state.nix.
      home.stateVersion = "26.05";

      programs.git = {
        enable = true;
        settings.user = {
          name = "Nicothekiller";
          email = "nicolasnaran@gmail.com";
        };
      };
    };
  };
}
