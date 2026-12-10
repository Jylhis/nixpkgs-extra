# Vibe Desktop, Mistral's desktop client for Vibe, from the prebuilt Electron .deb.
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeShellWrapper,
  patchelf,
  wrapGAppsHook3,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libGL,
  libayatana-appindicator,
  libdrm,
  libgbm,
  libnotify,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxkbfile,
  libxrandr,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  ripgrep,
  systemdLibs,
  xdg-utils,
  xdotool,
  zlib,

  # Command line arguments which are always passed to the application.
  commandLineArgs ? "",
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "vibe-desktop";
  version = "1.9.0";

  src = fetchurl {
    # Named so CI's cachix pushFilter keeps this unfree package out of the
    # public binary cache.
    name = "vibe-desktop-${finalAttrs.version}.deb";
    url = "https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-${finalAttrs.version}-amd64-linux.deb";
    hash = "sha256-vRK+FLTMQMYlLe/aP5PvQJrJV07l+zma8RKMXJ4qwPY=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeShellWrapper
    patchelf
    wrapGAppsHook3
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxkbfile
    libxrandr
    nspr
    nss
    pango
    pipewire
    systemdLibs
    zlib
  ];

  # Libraries Chromium loads with dlopen at run time.
  runtimeDependencies = [
    systemdLibs
    libGL
    libayatana-appindicator
    libnotify
    libpulseaudio
    libsecret
    libva
    pciutils
    pipewire
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;
  # The PyInstaller server appends its archive to the executable.
  dontStrip = true;
  # One wrapper, made in preFixup with the GApps arguments.
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/bin
    cp -r opt/Vibe $out/libexec/vibe-desktop

    # Needs libc.musl, which is absent; the glibc build next to it is used.
    rm -r $out/libexec/vibe-desktop/resources/app.asar.unpacked/node_modules/@koromix/koffi-linux-x64/musl_x64

    # Entries the app writes (portal, autostart) launch resolveLinuxLaunchPath(),
    # which returns process.execPath, the unwrapped binary, outside an AppImage.
    # Same-length edit of app.asar so no offsets move: it now honours
    # VIBE_DESKTOP_LAUNCHER, which the wrapper sets. Electron does not check
    # the asar integrity hashes on Linux.
    old='  if (!isRunningInsideAppImage(env2, execPath)) return execPath;'
    new='  return env2.VIBE_DESKTOP_LAUNCHER ?? execPath;'
    new="$new$(printf '%*s' $((''${#old} - ''${#new})) "")"
    asar=$out/libexec/vibe-desktop/resources/app.asar
    size=$(stat -c %s "$asar")
    # substituteInPlace refuses input with null bytes, so use sed and check.
    sed -i "s|$old|$new|" "$asar"
    test "$(grep -aFc "$new" "$asar")" = 1
    ! grep -aqF "$old" "$asar"
    test "$(stat -c %s "$asar")" = "$size"

    # electron-updater picks its updater from this file. Without it the
    # AppImage updater stays inactive while APPIMAGE is unset, and the
    # store is read-only anyway.
    rm $out/libexec/vibe-desktop/resources/package-type

    install -Dm644 usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png \
      $out/share/icons/hicolor/512x512/apps/le-chat-desktop.png
    # The portal entry the app writes names its icon after the app id.
    ln -s le-chat-desktop.png \
      $out/share/icons/hicolor/512x512/apps/ai.mistral.lechat.desktop.png

    ln -sf ${lib.getExe ripgrep} $out/libexec/vibe-desktop/resources/bin/rg

    # The doubled suffix is upstream's: the window's app id is
    # ai.mistral.lechat.desktop and launchers look up <app_id>.desktop.
    install -Dm644 usr/share/applications/ai.mistral.lechat.desktop.desktop \
      $out/share/applications/ai.mistral.lechat.desktop.desktop
    substituteInPlace $out/share/applications/ai.mistral.lechat.desktop.desktop \
      --replace-fail "Exec=/opt/Vibe/le-chat-desktop %U" "Exec=vibe-desktop %U"

    runHook postInstall
  '';

  # Chromium picks the keyring from XDG_CURRENT_DESKTOP and falls back to an
  # unencrypted store on desktops it does not know (Hyprland, Sway, niri).
  # The app refuses that store and then forgets the sign-in on exit, so name
  # the Secret Service everywhere but on KDE, where Chromium uses KWallet.
  preFixup = ''
    makeShellWrapper $out/libexec/vibe-desktop/le-chat-desktop $out/bin/vibe-desktop \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : ${
        lib.makeBinPath [
          xdotool
          xdg-utils
        ]
      } \
      --unset APPIMAGE \
      --set VIBE_DESKTOP_LAUNCHER $out/bin/vibe-desktop \
      --run 'case "''${XDG_CURRENT_DESKTOP-}" in *KDE*) passwordStore= ;; *) passwordStore=--password-store=gnome-libsecret ;; esac' \
      --add-flags '$passwordStore' \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --add-flags ${lib.escapeShellArg commandLineArgs}

    # The Electron native modules would otherwise take libstdc++ and libgcc_s
    # from the PyInstaller tree, which autoPatchelf searches first. Hooks run
    # in order, so this one goes after autoPatchelf's.
    fixNativeModuleRunpath() {
      local file rpath
      for file in $(find $out/libexec/vibe-desktop/resources/app.asar.unpacked -name '*.node'); do
        rpath=$(patchelf --print-rpath "$file" | tr : '\n' | grep -v /_internal | paste -sd: || true)
        patchelf --set-rpath "${stdenv.cc.cc.lib}/lib''${rpath:+:$rpath}" "$file"
      done
    }
    postFixupHooks+=(fixNativeModuleRunpath)
  '';

  # No updateScript: the update feed is
  # https://chat.mistral.ai/api/desktop/updates (electron-updater, generic
  # provider). It sits behind a bot challenge, so nix-update cannot track it.
  # A bump changes version and hash together.
  passthru.category = "Desktop applications";

  meta = {
    description = "Desktop client for Mistral AI Vibe";
    homepage = "https://docs.mistral.ai/vibe/code/desktop/linux";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "vibe-desktop";
    platforms = [ "x86_64-linux" ];
  };
})
