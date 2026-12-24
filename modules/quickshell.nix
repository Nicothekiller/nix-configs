{ ... }:

{
  flake.modules.nixos.quickshell = { pkgs, ... }: {
    security.pam.services.quickshell = { };

    environment.systemPackages = with pkgs; [
      quickshell
      playerctl
      libnotify
      networkmanagerapplet
      hyprpolkitagent
    ];
  };

  flake.modules.homeManager.quickshell = { pkgs, ... }: {
    xdg.configFile."quickshell" = {
      source = ../dotfiles/quickshell;
      recursive = true;
    };

    services.hyprpolkitagent.enable = true;

    systemd.user.services.quickshell = {
      Unit = {
        Description = "Quickshell desktop shell";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${pkgs.quickshell}/bin/quickshell";
        Restart = "on-failure";
        RestartSec = 1;
      };
      Install = {
        WantedBy = [ "graphical-session.target" ];
      };
    };
  };
}
