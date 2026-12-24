-- Hyprland configuration (Lua) — https://wiki.hypr.land/Configuring/Start/

hl.on("hyprland.start", function()
	hl.exec_cmd(
		"systemd-inhibit --who='Hyprland' --why='power button to session panel' --what=handle-power-key --mode=block sleep infinity"
	)
end)

hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("QT_QPA_PLATFORMTHEME_QT6", "qt6ct")
hl.env("XCURSOR_THEME", "breeze_cursors")
hl.env("XDG_MENU_PREFIX", "")

hl.config({
	input = {
		kb_layout = "latam",
		numlock_by_default = true,
		kb_options = "caps:swapescape",
		follow_mouse = 0,
		touchpad = {
			tap_to_click = true,
			natural_scroll = false,
		},
	},
	general = {
		gaps_in = 5,
		gaps_out = 5,
		border_size = 2,
		layout = "scrolling",
		["col.active_border"] = "rgba(89b4facc)",
		["col.inactive_border"] = "rgba(45475a88)",
	},
	decoration = {
		rounding = 12,
		active_opacity = 1.0,
		inactive_opacity = 1.0,
		shadow = {
			enabled = true,
			range = 30,
			render_power = 4,
			offset = "0 5",
			color = "rgba(00000070)",
		},
		blur = {
			enabled = true,
			size = 3,
			passes = 2,
			vibrancy = 0.1696,
		},
		-- Hyprland 0.57 window wobble (compiz-style). See
		-- https://wiki.hypr.land/configuring/core/config-options/#wobble
		wobble = {
			enabled = true,
			mesh = 12,
			stiffness = 200,
			damping = 12,
			mass = 1,
			intensity = 0.2,
		},
	},
	misc = {
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
	},
	xwayland = {
		force_zero_scaling = true,
	},
	dwindle = {
		preserve_split = true,
	},
	master = {
		mfact = 0.5,
	},
	cursor = {
		no_hardware_cursors = os.getenv("HYPR_NO_HW_CURSORS") == "1" and 1 or 2,
	},
})

-- Monitor Manager owns the saved rules. Use the laptop fallback if its file
-- is missing or cannot be loaded. Unlisted outputs use Hyprland's defaults.
local configHome = os.getenv("XDG_CONFIG_HOME")
if not configHome or configHome == "" then
	configHome = os.getenv("HOME") .. "/.config"
end
local hasMonitorConfig = pcall(dofile, configHome .. "/hypr/monitors-plugin.lua")
if not hasMonitorConfig then
	hl.monitor({
		output = "eDP-1",
		mode = "preferred",
		position = "auto",
		scale = tonumber(os.getenv("HYPR_MONITOR_SCALE")) or 1,
	})
end

-- Lock QEMU's virtual output to 1920x1080 so host window tiling doesn't
-- shrink the guest resolution.
hl.monitor({
	output = "Virtual-1",
	mode = "1920x1080@60",
	position = "auto",
	scale = 1,
})

require("binds")
require("windowrules")

-- Matugen-generated border colors (written to ~/.config/hypr/colors.lua).
pcall(dofile, configHome .. "/hypr/colors.lua")
