{ ... }:

{
  flake.modules.nixos.quickshell = { pkgs, ... }: {
    security.pam.services.quickshell = { };

    # Never auto-suspend on idle; only suspend when triggered explicitly.
    services.logind.settings.Login.IdleAction = "ignore";

    environment.systemPackages = with pkgs; [
      quickshell
      playerctl
      libnotify
      networkmanagerapplet
      hyprpolkitagent
      brightnessctl
      cliphist
      wl-clipboard
      overskride
      grim
      slurp
      satty
    ];
  };

  flake.modules.homeManager.quickshell = { pkgs, ... }: {
    xdg.configFile."quickshell" = {
      source = ../dotfiles/quickshell;
      recursive = true;
    };

    # Mask XDG autostart tray applets that duplicate Quickshell widgets/OSDs
    # while keeping their GUI apps (nm-connection-editor, firewall-config).
    xdg.configFile."autostart/nm-applet.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';

    xdg.configFile."autostart/firewall-applet.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';

    services.hyprpolkitagent.enable = true;

    services.cliphist = {
      enable = true;
      allowImages = true;
    };

    services.hypridle = {
      enable = true;
      settings = {
        general = {
          lock_cmd = "qs ipc call shell lock";
          before_sleep_cmd = "loginctl lock-session";
          after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
        };

        listener = [
          {
            # Turn screens off after 1 minute when already locked (e.g. manual lock).
            timeout = 60;
            on-timeout = ''sh -c '[ -f "$XDG_RUNTIME_DIR/quickshell-locked" ] && hyprctl dispatch "hl.dsp.dpms({ action = \"off\" })"' '';
            on-resume = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
          }
          {
            # Lock screen after 5 minutes of inactivity.
            timeout = 300;
            on-timeout = "loginctl lock-session";
          }
          {
            # Turn screens off 1 minute after the 5-minute idle lock.
            timeout = 360;
            on-timeout = "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'";
            on-resume = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
          }
        ];
      };
    };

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
