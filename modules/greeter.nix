{ ... }:

{
  flake.modules.nixos.greeter =
    { pkgs, ... }:
    let
      greeterShell = ../dotfiles/quickshell-greeter/shell.qml;
      greeterWallpaper = ../dotfiles/backgrounds/joucho-azul-bg.jpg;
      greeterHyprConf = pkgs.writeText "greetd-hyprland.lua" ''
        hl.env("XCURSOR_THEME", "breeze_cursors")
        hl.env("XCURSOR_SIZE", "24")
        hl.env("GREETER_WALLPAPER", "${greeterWallpaper}")

        hl.config({
          misc = {
            disable_hyprland_logo = true,
            disable_splash_rendering = true,
          },
          animations = {
            enabled = false,
          },
          input = {
            kb_layout = "latam",
            numlock_by_default = true,
            kb_options = "caps:swapescape",
          },
          cursor = {
            no_hardware_cursors = os.getenv("HYPR_NO_HW_CURSORS") == "1" and 1 or 2,
          },
        })

        hl.monitor({
          output = "Virtual-1",
          mode = "1920x1080@60",
          position = "auto",
          scale = 1,
        })

        hl.on("hyprland.start", function()
          hl.exec_cmd("${pkgs.quickshell}/bin/quickshell -p ${greeterShell}; ${pkgs.hyprland}/bin/hyprctl dispatch exit")
        end)
      '';
    in
    {
      services.greetd = {
        enable = true;
        settings = {
          default_session = {
            command = "${pkgs.hyprland}/bin/start-hyprland -- -c ${greeterHyprConf}";
            user = "greeter";
          };
        };
      };
    };
}
