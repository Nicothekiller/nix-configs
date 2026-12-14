{ ... }:

{
  flake.modules.nixos.nix = {
    nixpkgs.config.allowUnfree = true;
    nix = {
      # Replaced by programs.nh clean (keeps N generations + time window,
      # which nix.gc cannot express). Kept for reference.
      # gc = {
      #   automatic = true;
      #   dates = "daily";
      #   options = "--delete-older-than 7d";
      # };
      settings = {
        auto-optimise-store = true;
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        # These append to the official cache.nixos.org; they do not
        # replace it.
        substituters = [
          "https://yuuhikaze.cachix.org"
          "https://noctalia.cachix.org"
        ];
        trusted-public-keys = [
          "yuuhikaze.cachix.org-1:AtGF4hsoNZahll0Ew3U8fH1CpzKl+OJFPM1tw9qNsYo="
          "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        ];
        trusted-users = [
          "root"
          "nic"
        ];
      };
    };
    programs.nix-ld.enable = true;
    programs.nh = {
      enable = true;
      flake = "/etc/nixos";
      clean.enable = true;
      clean.extraArgs = "--keep-since 4d --keep 5";
    };
    # Delay catch-up runs of the persistent weekly timer so nh-clean does
    # not compete for disk I/O immediately during boot.
    systemd.timers.nh-clean.timerConfig.RandomizedDelaySec = "15m";
  };
}
