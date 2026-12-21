# config.nu
#
# Installed by:
# version = "0.104.0"
#
# This file is used to override default Nushell settings, define
# (or import) custom commands, or run any other startup tasks.
# See https://www.nushell.sh/book/configuration.html
#
# This file is loaded after env.nu and before login.nu
#
# You can open this file in your default editor using:
# config nu
#
# See `help config nu` for more options
#
# You can remove these comments if you want or leave
# them for future reference.

# Disable zoxide, carapacce, and starship since now we handle that with home manager
# zoxide
# source ~/.zoxide.nu

# starship
# mkdir ($nu.data-dir | path join "vendor/autoload")
# starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")

# env
$env.config.buffer_editor = "nvim"
$env.EDITOR = "nvim"
$env.config.show_banner = false
$env.config.edit_mode = "vi"

# for history isolation
$env.config.history.file_format = "sqlite"
$env.config.history.isolation = true

$env.config.use_kitty_protocol = true

# for python venv, starship already does this.
$env.VIRTUAL_ENV_DISABLE_PROMPT = true

# add .local/bin to path
$env.PATH = ($env.PATH | append [$"($env.HOME)/.local/bin", $"($env.HOME)/.cargo/bin"])

# aliases
alias lg = lazygit
alias cat = bat
# broken with home manager, handle in shell.nix
# alias cd = z
alias ip = ip -color

# functions

# For renaming tabs in tern or kitty more easily
def krn [str: string] {
  if ("TERN_PANE" in $env) {
    tern rename $env.TERN_PANE $str
  } else if ("KITTY_WINDOW_ID" in $env) {
    kitten @ set-tab-title $str
  } else {
    error make { msg: "krn only supports tern and kitty" }
  }
}

# Helper to open a new tab in tern and rename it to $title.
def tern-new-tab [title: string, cmd: list<string> = []] {
  let out = if ($cmd | is-empty) {
    tern new tab --cwd $env.PWD --json | from json
  } else {
    tern new tab --cwd $env.PWD --json -- ...$cmd | from json
  }
  let target = (
    if ("id" in $out) { $out.id }
    else if ("block_id" in $out) { $out.block_id }
    else if ("pane" in $out) { $out.pane }
    else { "@focused" }
  )
  tern rename $target $title
}

# Opens a dev setup in tern or kitty.
#
# By default, it opens:
# - Neovim in the current tab
# - opencode in another tab (only when -o / --oc is passed)
# - A tab for commands
def dev [
  --oc (-o) # Include an opencode tab
  --nix-shell (-n) # Run nix develop as well
] {
  let in_tern = ("TERN_PANE" in $env)
  let in_kitty = ("KITTY_WINDOW_ID" in $env)

  if (not $in_tern) and (not $in_kitty) {
    error make { msg: "dev only supports tern and kitty" }
  }

  if $nix_shell {
    print $"(ansi green)Adding nix dependencies to cache...(ansi reset)"
    nix develop -c echo done
  }

  if $in_tern {
    tern rename $env.TERN_PANE nvim
    if $oc {
      if $nix_shell {
        tern-new-tab opencode [nix develop -c -- opencode]
      } else {
        tern-new-tab opencode [opencode]
      }
    }
    if $nix_shell {
      tern-new-tab commands [nix develop -c nu]
      nix develop -c -- nu -e nvim
    } else {
      tern-new-tab commands
      nvim
    }
  } else {
    kitten @ set-tab-title nvim
    if $oc {
      if $nix_shell {
        kitten @ launch --type=tab --title=opencode --cwd=current -- nix develop -c -- opencode
      } else {
        kitten @ launch --type=tab --title=opencode --cwd=current -- opencode
      }
    }
    if $nix_shell {
      kitten @ launch --type=tab --title=commands --cwd=current -- nix develop -c nu
      kitten @ send-text "nix develop -c -- nu -e nvim\n"
    } else {
      kitten @ launch --type=tab --title=commands --cwd=current
      kitten @ send-text "nvim\n"
    }
  }
}

# carapace config
# source $"($nu.cache-dir)/carapace.nu"
