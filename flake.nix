{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:denful/import-tree";
    luciole.url = "github:noctalia-dev/luciole/cachix";

    helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Absolute path input on purpose: Cisco requires an account to
    # download the .deb and there is nowhere to upload it, the version
    # is frozen at 9.0.1, and flake inputs evaluate without --impure
    # (unlike a git-ignored relative path, which Nix skips unless
    # git add-ed).
    cisco-packet-tracer-deb = {
      url = "path:/home/nic/Downloads/CiscoPacketTracer_901_Ubuntu_64bit.deb";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-parts.flakeModules.modules
        (inputs.import-tree ./modules)
      ];
    };
}
