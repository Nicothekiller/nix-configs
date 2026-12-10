{ ... }:

{
  flake.modules.nixos.system-state = {
    # 25.11 with home.stateVersion = "26.05" is intentional (Home Manager
    # was adopted later). Never bump either to "fix" the skew on
    # existing installs.
    system.stateVersion = "25.11";
  };
}
