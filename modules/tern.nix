{ ... }:

{
  flake.modules.nixos.tern =
    { pkgs, ... }:
    let
      runtimeLibs = with pkgs; [
        alsa-lib
        libglvnd
        libpulseaudio
        libxcb
        libxkbcommon
        linux-pam
        pipewire
        vulkan-loader
        wayland
      ];

      tern = pkgs.stdenvNoCC.mkDerivation {
        pname = "tern";
        version = "1.0.1";

        src = pkgs.fetchurl {
          url = "https://build.stencil.so/d/tern/20261220-234644-5803524/Tern-1.0.1-linux-x86_64.tar.gz";
          hash = "sha256-qfRVenGzHYBBJRl0kqe/fIhLm3tZ7EF+lfrjcYFf23E=";
        };

        nativeBuildInputs = with pkgs; [
          autoPatchelfHook
          copyDesktopItems
          makeWrapper
        ];

        buildInputs = [ pkgs.stdenv.cc.cc.lib ];

        desktopItems = [
          (pkgs.makeDesktopItem {
            name = "tern";
            desktopName = "Tern";
            comment = "Tern terminal emulator";
            exec = "tern";
            categories = [
              "System"
              "TerminalEmulator"
            ];
            terminal = false;
          })
        ];

        installPhase = ''
          runHook preInstall

          install -Dm755 tern "$out/bin/tern"
          install -Dm644 LICENSE "$out/share/doc/tern/LICENSE"
          install -Dm644 THIRD-PARTY-NOTICES.txt "$out/share/doc/tern/THIRD-PARTY-NOTICES.txt"

          wrapProgram "$out/bin/tern" \
            --prefix LD_LIBRARY_PATH : "${pkgs.lib.makeLibraryPath runtimeLibs}"

          runHook postInstall
        '';

        meta = {
          description = "Tern terminal emulator";
          homepage = "https://stencil.so/tern";
          license = pkgs.lib.licenses.unfree;
          mainProgram = "tern";
          platforms = [ "x86_64-linux" ];
        };
      };
    in
    {
      environment.systemPackages = [ tern ];
    };
}
