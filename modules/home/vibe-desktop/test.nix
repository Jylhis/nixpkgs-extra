{
  lib,
  pkgs,
  module,
  testLib,
  ...
}:
let
  inherit (testLib)
    evalHome
    expect
    allOf
    noFailedAssertions
    runCases
    ;

  stub = pkgs.callPackage (
    {
      writeShellScriptBin,
      commandLineArgs ? "",
    }:
    writeShellScriptBin "vibe-desktop" "echo ${commandLineArgs}"
  ) { };

  enabled =
    extra:
    evalHome [
      module
      {
        programs.vibe-desktop = {
          enable = true;
          package = stub;
        }
        // extra;
      }
    ];

  off = evalHome [ module ];
  plain = enabled { };
  withArgs = enabled {
    commandLineArgs = [
      "--flag"
      "two words"
    ];
  };
  withSettings = enabled {
    settings = {
      showTrayIconEnabled = true;
    };
  };
  autostart = enabled { autostart.enable = true; };
  conflict = evalHome [
    module
    {
      programs.vibe-desktop = {
        enable = true;
        package = stub;
        autostart.enable = true;
        settings.openAtLogin = true;
      };
    }
  ];
  urlHandler = enabled { defaultUrlHandler = true; };

  hasPackage = cfg: lib.any (p: (p.name or "") == "vibe-desktop") cfg.home.packages;
  activationFile = pkgs.writeText "vibe-activation" withSettings.home.activation.vibeDesktopConfig.data;
  autostartText = autostart.xdg.configFile."autostart/vibe-desktop.desktop".text;
  autostartActivation = pkgs.writeText "vibe-autostart-activation" autostart.home.activation.vibeDesktopConfig.data;
in
(runCases "home-vibe-desktop" {
  off-by-default = allOf [
    (expect (!off.programs.vibe-desktop.enable) "enabled without enable = true")
    (expect (!hasPackage off) "package installed while disabled")
    (expect (!(off.home.activation ? vibeDesktopConfig)) "activation while disabled")
  ];
  installs-package = allOf [
    (noFailedAssertions plain)
    (expect (builtins.elem stub plain.home.packages) "package not installed")
  ];
  arguments-applied = allOf [
    (expect (builtins.elem withArgs.programs.vibe-desktop.finalPackage withArgs.home.packages) "final package not installed")
    (expect (lib.hasInfix "echo --flag 'two words'" withArgs.programs.vibe-desktop.finalPackage.text) "arguments not shell-escaped into the package")
  ];
  empty-arguments-keep-package = expect (
    plain.programs.vibe-desktop.finalPackage == stub
  ) "package overridden without arguments";
  settings-activation = allOf [
    (expect (withSettings.home.activation ? vibeDesktopConfig) "settings activation missing")
    (expect (lib.hasInfix "|| exit 0" plain.home.activation.vibeDesktopConfig.data) "no early exit without settings")
    (expect (
      !(lib.hasInfix "|| exit 0" withSettings.home.activation.vibeDesktopConfig.data)
    ) "early exit with settings")
  ];
  autostart-entry = allOf [
    (noFailedAssertions autostart)
    (expect (lib.hasInfix "/bin/vibe-desktop --autostart\n" autostartText) "autostart Exec missing")
    (expect (lib.hasInfix "Icon=le-chat-desktop" autostartText) "autostart icon missing")
    (expect (autostart.home.activation ? vibeDesktopConfig) "openAtLogin = false not merged")
    (expect (
      !(plain.xdg.configFile ? "autostart/vibe-desktop.desktop")
    ) "autostart entry without autostart.enable")
  ];
  autostart-conflict = expect (
    !(builtins.tryEval conflict.programs.vibe-desktop.enable).success
  ) "settings.openAtLogin = true with autostart.enable does not assert";
  default-url-handler = allOf [
    (expect (
      urlHandler.xdg.mimeApps.defaultApplications."x-scheme-handler/lechat"
      == [ "ai.mistral.lechat.desktop.desktop" ]
    ) "lechat handler not set")
    (expect (
      !(plain.xdg.mimeApps.defaultApplications ? "x-scheme-handler/lechat")
    ) "lechat handler set by default")
  ];
}).overrideAttrs
  (old: {
    # The merge itself: app-written keys survive, set keys win, dropped keys go.
    buildCommand = old.buildCommand + ''

      activation() { grep -o "${builtins.storeDir}/[^ ]*$1" "$2" | head -n1; }
      pruneJq=$(activation vibe-desktop-prune.jq ${activationFile})
      settingsJson=$(activation vibe-desktop-settings.json ${activationFile})
      jq=${lib.getExe pkgs.jq}
      cur='{"installId":"abc","showTrayIconEnabled":false,"dropped":true,"authOidcTokens":{"a":1}}'
      old='{"showTrayIconEnabled":true,"dropped":true}'
      got=$(echo "$cur" | $jq -c --argjson old "$old" --slurpfile new "$settingsJson" -f "$pruneJq")
      want='{"installId":"abc","showTrayIconEnabled":true,"authOidcTokens":{"a":1}}'
      [ "$got" = "$want" ] || { echo "merge: got $got, want $want" >&2; exit 1; }
      got=$(echo "$cur" | $jq -c --argjson old '{}' --slurpfile new "$settingsJson" -f "$pruneJq")
      want='{"installId":"abc","showTrayIconEnabled":true,"dropped":true,"authOidcTokens":{"a":1}}'
      [ "$got" = "$want" ] || { echo "no copy: got $got, want $want" >&2; exit 1; }

      autostartJson=$(activation vibe-desktop-settings.json ${autostartActivation})
      [ "$($jq -c . "$autostartJson")" = '{"openAtLogin":false}' ] \
        || { echo "autostart settings: $(cat "$autostartJson")" >&2; exit 1; }
    '';
  })
