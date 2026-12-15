{ ... }:

{
  flake.modules.nixos.file-manager =
    { pkgs, ... }:
    {
      environment.systemPackages = [ pkgs.luciole ];
      services.gvfs.enable = true;
    };
}
