{ inputs, ... }:

{
  flake.modules.nixos.cli-tools = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      neovim
      bat
      btop
      clang
      fd
      gh
      git
      gnumake
      lazydocker
      lazygit
      nixfmt
      python3
      ripgrep
      rustup
      sqlite
      tree-sitter
      wget
      typst
      inputs.autolith.packages.${pkgs.stdenv.hostPlatform.system}.default
      poppler-utils
      openssl
      nil
    ];
  };
}
