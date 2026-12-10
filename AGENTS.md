# AGENTS.md

This is a NixOS system configuration repository using Nix Flakes. It defines
reproducible NixOS installations for multiple x86_64-linux hosts. The entire
codebase is written in the Nix expression language.

The user will rebuild when needed, dont rebuild unless specifically asked.

## Architecture

This repository uses the dendritic pattern with `flake-parts` and
`import-tree`:

- Every `.nix` file under `modules/` is automatically imported as a
  flake-parts module.
- Shared features publish NixOS modules through
  `flake.modules.nixos.<feature>` and Home Manager modules through
  `flake.modules.homeManager.<feature>`.
- Host definitions include all shared NixOS modules automatically.
- The Home Manager base module includes all shared Home Manager modules
  automatically.
- Files under `hosts/<hostname>/` are ordinary NixOS modules and contain only
  hardware configuration or host-specific overrides.

There is intentionally no shared `configuration.nix`, package aggregator, or
manual module import list. Add shared features under `modules/`; add
host-specific settings under the corresponding `hosts/` directory.

Intentional choices that must not be "fixed" are documented as comments in
the code they apply to (e.g. `modules/network.nix`, `modules/ssh.nix`,
`modules/tailscale.nix`).

## Build / Rebuild Commands

There is no Makefile or task runner. All operations use `nh` for rebuilding and garbage collection along with `nix` for other commands.

## Formatting

The project uses `nixfmt` (installed in `modules/cli-tools.nix`). There is no
pre-commit hook or CI pipeline enforcing formatting.

```bash
# Format a single file
nixfmt <file.nix>

# Format all nix files
find . -name '*.nix' -exec nixfmt {} +
```

## Testing / Validation

There are no unit tests or automated NixOS VM tests defined. Manual VM testing
is useful for activation and desktop behavior; evaluation is validated by
building the configuration:

```bash
# Dry-run build to catch evaluation errors without writing to the store
nix build path:.#nixosConfigurations.nic-on-nixosbtw.config.system.build.toplevel --dry-run
```

## Code Style Guidelines

### Language: Nix

All files are `.nix`. No other languages are used. Familiarize yourself with
the NixOS module system before making changes.

### File and Directory Naming

- Files: lowercase, kebab-case for multi-word (`local-configuration.nix`)
- Directories: lowercase, kebab-case (`nic-on-nixosbtw2`)
- One domain concern per module file in `modules/`

### Module Signature

Every hand-written module uses a function signature with `...` and only the
parameters it actually references:
- Only include parameters (`config`, `pkgs`, `lib`, etc.) if they are used
  in the module body. Do not add unused parameters.
- Always include `...` in the signature to accept extra arguments.
- Host `local-configuration.nix` files may use a bare attrset (no function
  signature) when no parameters are needed.
- `hardware-configuration.nix` files are auto-generated -- do not edit them.
- keep file content within scope. Dont mix many different unrelated changes into single files.

### Indentation and Formatting

Whatever nixfmt likes, as long as codebase is consistent. Main priority is clean code and understandable consistent structures.

### Attribute Path Style

Try to group related things where possible (eg: service configs). Whatever looks best on the situation.

### Imports

- Shared modules under `modules/` are auto-imported; do not add manual import
  lists for them.
- Host definitions in `modules/hosts.nix` explicitly reference the matching
  hardware and local configuration files under `hosts/`.
- Hardware configs use `modulesPath` string concatenation for nixpkgs internals.

### Error Handling

This is a purely declarative configuration -- no explicit error handling
(`assert`, `throw`, `tryEval`). Errors are caught at `nixos-rebuild` evaluation
time. If you need conditional configuration, use `lib.mkIf`.

### Adding a New Module

1. Create a focused `.nix` file under `modules/`.
2. Publish the feature as `flake.modules.nixos.<feature>`,
   `flake.modules.homeManager.<feature>`, or both.
3. Keep each file focused on one concern. Multiple files may contribute to the
   same feature name when a feature needs to be split by implementation detail.
4. Do not add the file to an import list; `import-tree` discovers it
   automatically.

### Adding a New Host

1. Create `hosts/<hostname>/` directory
2. Generate `hardware-configuration.nix` with `nixos-generate-config`
3. Create `local-configuration.nix` with host-specific overrides (at minimum: `networking.hostName`)
4. Add a new `nixosConfigurations.<hostname>` entry in `modules/hosts.nix`

## Git Conventions

- Commit messages follow **Conventional Commits**: `feat:`, `chore:`, etc.
- Lowercase, imperative descriptions, no trailing period
- Examples: `feat: add docker`, `chore: update flake`, `feat: modularize nix configs`
- Linear history on `master` branch (no feature branches observed)
