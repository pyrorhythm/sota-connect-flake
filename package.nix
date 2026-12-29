{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  desktop-file-utils,
  binutils,
  glib,
  gtk3,
  gsettings-desktop-schemas,
  gdk-pixbuf,
  at-spi2-core,
  cairo,
  pango,
  harfbuzz,
  fontconfig,
  libepoxy,
  wayland,
  libayatana-appindicator,
  libayatana-indicator,
  ayatana-ido,
  libdbusmenu,
  libsecret,
  curl,
  zlib,
  openjdk25,
}:

let
  assets.aarch64-linux = {
    name = "sota-connect-linux-arm64.deb";
    hash = "sha256-62C1q1JuSOLiqv8uPMKxKVkLbeOam2cdpnGmrNkamF4=";
  };
  asset = assets.${stdenvNoCC.hostPlatform.system};
  desktop = "org.interhive.sota.connect.desktop";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "sota-connect";
  version = "1.9.8";
  src = fetchurl {
    inherit (asset) name hash;
    url = "https://github.com/sotavpn/sotavpn-app/releases/download/v${finalAttrs.version}/${asset.name}";
  };

  nativeBuildInputs = [ dpkg autoPatchelfHook wrapGAppsHook3 ];
  buildInputs = [
    stdenv.cc.cc.lib
    glib gtk3 gsettings-desktop-schemas gdk-pixbuf at-spi2-core
    cairo pango harfbuzz fontconfig libepoxy wayland
    libayatana-appindicator libayatana-indicator ayatana-ido libdbusmenu
    libsecret curl zlib
  ];

  dontUnpack = true;
  dontStrip = true;
  dontWrapGApps = true;
  installPhase = ''
    runHook preInstall
    # Extract the data archive only. Never run Debian's service or group scripts.
    dpkg-deb -x "$src" unpacked
    mkdir -p "$out"/{bin,lib,libexec,share}
    cp -r unpacked/usr/lib/sota-connect "$out/lib/"
    cp -r unpacked/usr/libexec/sota-connect "$out/libexec/"
    cp -r unpacked/usr/share/{applications,icons} "$out/share/"
    substituteInPlace "$out/share/applications/${desktop}" \
      --replace-fail /usr/bin/sotavpn "$out/bin/sotavpn"
    runHook postInstall
  '';

  preFixup = ''
    # The Flutter runner locates data/ relative to its real executable.
    # Wrap only the GUI, never the privileged helper.
    app="$out/lib/sota-connect"
    addAutoPatchelfSearchPath "$app/lib" "${openjdk25.home}/lib"
    makeWrapper "$app/sotavpn" "$out/bin/sotavpn" \
      "''${gappsWrapperArgs[@]}" --prefix LD_LIBRARY_PATH : "$app/lib"
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ desktop-file-utils binutils ];
  installCheckPhase = ''
    runHook preInstallCheck
    desktop-file-validate "$out/share/applications/${desktop}"
    test -s "$out/share/icons/hicolor/256x256/apps/org.interhive.sota.connect.png"
    test -x "$out/bin/sotavpn"
    test -x "$out/libexec/sota-connect/kittend"
    app="$out/lib/sota-connect"
    test -s "$app/data/icudtl.dat"
    test -s "$app/data/flutter_assets/AssetManifest.bin"
    test -s "$app/lib/libapp.so"
    dynamic=("$app/sotavpn" "$app/lib/"*.so "$app/lib/crashpad_handler")
    for elf in "''${dynamic[@]}" "$out/libexec/sota-connect/kittend"; do
      # Check the final, patched load segments on 16 KiB page systems.
      readelf -lW "$elf" | awk '
        $1 == "LOAD" {
          loads++
          if (strtonum($NF) < 16384 || (strtonum($2) - strtonum($3)) % 16384) exit 1
        }
        END { if (!loads) exit 1 }
      ' || { echo "Invalid load segments: $elf"; exit 1; }
    done
    # Ask the loader to resolve dependencies without starting the client.
    loader='${stdenv.cc.bintools.dynamicLinker}'
    for elf in "''${dynamic[@]}"; do
      "$loader" --list "$elf" >/dev/null
    done
    for exe in "$app/sotavpn" "$app/lib/crashpad_handler"; do
      test "$(patchelf --print-interpreter "$exe")" = "$loader"
    done
    runHook postInstallCheck
  '';

  meta = {
    description = "Sota Connect VPN desktop client";
    homepage = "https://github.com/sotavpn/sotavpn-app";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames assets;
    mainProgram = "sotavpn";
  };
})
