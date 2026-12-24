{ ... }:

{
  flake.modules.nixos.secrets = {
    # Secret Service provider for desktop apps and NetworkManager secrets.
    services.gnome.gnome-keyring.enable = true;

    # Auto-unlock the Login keyring with the password typed at greetd.
    # greetd has its own PAM service (it cannot reuse the login stack for
    # this, see nixpkgs#357201).
    security.pam.services.greetd.enableGnomeKeyring = true;

    # GUI to inspect/manage the keyring (Passwords and Keys).
    programs.seahorse.enable = true;
  };
}
