{ inputs, ... }:

{
  flake.modules.nixos.file-manager = {
    imports = [ inputs.luciole.nixosModules.default ];

    programs.luciole.enable = true;
    services.gvfs.enable = true;
  };
}
