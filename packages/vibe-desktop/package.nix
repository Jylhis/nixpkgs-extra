# Vibe Desktop, Mistral's desktop client for Vibe, from the prebuilt Electron .deb.
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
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
  systemd,
  xdg-utils,
  xdotool,
  zlib,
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
    makeWrapper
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
    systemd
    zlib
  ];

  # Libraries Chromium loads with dlopen at run time.
  runtimeDependencies = [
    (lib.getLib systemd)
    libGL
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

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/bin
    cp -r opt/Vibe $out/libexec/vibe-desktop

    # Needs libc.musl, which is absent; the glibc build next to it is used.
    rm -r $out/libexec/vibe-desktop/resources/app.asar.unpacked/node_modules/@koromix/koffi-linux-x64/musl_x64

    # electron-updater picks its updater from this file. Without it the
    # AppImage updater stays inactive while APPIMAGE is unset, and the
    # store is read-only anyway.
    rm $out/libexec/vibe-desktop/resources/package-type

    install -Dm644 usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png \
      $out/share/icons/hicolor/512x512/apps/le-chat-desktop.png

    # The doubled suffix is upstream's: StartupWMClass is
    # ai.mistral.lechat.desktop and Wayland launchers look up <app_id>.desktop.
    install -Dm644 usr/share/applications/ai.mistral.lechat.desktop.desktop \
      $out/share/applications/ai.mistral.lechat.desktop.desktop
    substituteInPlace $out/share/applications/ai.mistral.lechat.desktop.desktop \
      --replace-fail "Exec=/opt/Vibe/le-chat-desktop %U" "Exec=vibe-desktop %U"

    makeWrapper $out/libexec/vibe-desktop/le-chat-desktop $out/bin/vibe-desktop \
      --prefix PATH : ${
        lib.makeBinPath [
          xdotool
          xdg-utils
        ]
      } \
      --unset APPIMAGE \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"

    runHook postInstall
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
