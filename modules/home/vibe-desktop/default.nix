# Vibe Desktop, Mistral's Electron client. The app rewrites its own
# $XDG_CONFIG_HOME/le-chat-desktop/config.json (settings, sign-in tokens, window
# bounds), so this module merges `settings` into that file on activation
# instead of owning it: managed keys win, everything else is kept. The last
# applied settings are saved beside the config (.hm-settings.json) so a key
# dropped from `settings` is removed on the next activation. Keys the app
# wrote itself are never in that copy and survive.
#
# The app's own "open at login" setting writes an autostart entry that names
# the launcher by store path, which goes stale after an upgrade and a garbage
# collection. `autostart.enable` writes an entry that Home Manager keeps
# current and turns the app's setting off so the two do not coexist.
#
# The package is unfree: allow it with nixpkgs.config.allowUnfreePredicate.
{
  config,
  lib,
  pkgs,
  extraPkgs,
  ...
}:
let
  cfg = config.programs.vibe-desktop;
  configDir = "${config.xdg.configHome}/le-chat-desktop";
  configFile = "${configDir}/config.json";
  stateFile = "${configDir}/.hm-settings.json";

  effectiveSettings = cfg.settings // lib.optionalAttrs cfg.autostart.enable { openAtLogin = false; };
  settingsFile = (pkgs.formats.json { }).generate "vibe-desktop-settings.json" effectiveSettings;

  # Arrays count as leaves, so a dropped list key is removed whole.
  pruneFilter = pkgs.writeText "vibe-desktop-prune.jq" ''
    def leaves($pre): to_entries[] | . as {$key, $value}
      | if ($value | type) == "object" then $value | leaves($pre + [$key])
        else $pre + [$key] end;
    def drop_empty($p):
      if ($p | length) > 0 and getpath($p) == {} then delpaths([$p]) | drop_empty($p[:-1])
      else . end;
    ([$old | leaves([])] - [$new[0] | leaves([])]) as $gone
    | reduce $gone[] as $p (.; delpaths([$p]) | drop_empty($p[:-1]))
    | . * $new[0]
  '';
in
{
  imports = [ ../../common.nix ];

  options.programs.vibe-desktop = {
    enable = lib.mkEnableOption "Vibe Desktop, the Mistral AI desktop client (unfree: allow it in `nixpkgs.config`)";

    package = lib.mkOption {
      type = lib.types.package;
      default = extraPkgs.vibe-desktop;
      defaultText = lib.literalExpression "pkgs.vibe-desktop";
      description = "The vibe-desktop package.";
    };

    commandLineArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "--password-store=gnome-libsecret" ];
      description = ''
        Arguments added to every launch of the app. Each element is one
        argument and is shell-escaped. The package must accept a
        `commandLineArgs` override argument.
      '';
    };

    finalPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      defaultText = lib.literalExpression "the package with commandLineArgs applied";
      description = "The package with {option}`commandLineArgs` applied. It is the one installed.";
    };

    settings = lib.mkOption {
      inherit (pkgs.formats.json { }) type;
      default = { };
      example = lib.literalExpression ''
        {
          showTrayIconEnabled = true;
          notificationsMode = "all";
          codeKeepAwakeEnabled = false;
        }
      '';
      description = ''
        Keys merged into {file}`$XDG_CONFIG_HOME/le-chat-desktop/config.json`
        on activation. Keys set here win, keys the app wrote are kept and keys
        removed from this option are removed from the file. The app rewrites
        the file when it exits, so it should not be running during activation.
      '';
    };

    autostart.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to start the app at login with an autostart entry managed by
        Home Manager. This also sets the app's own `openAtLogin` setting to
        false, so that it does not write a second entry.
      '';
    };

    defaultUrlHandler = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to make the app the default handler of `lechat://` links. It
        only takes effect with {option}`xdg.mimeApps.enable`.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        programs.vibe-desktop.finalPackage =
          if cfg.commandLineArgs == [ ] then
            cfg.package
          else
            cfg.package.override { commandLineArgs = lib.escapeShellArgs cfg.commandLineArgs; };

        home.packages = [ cfg.finalPackage ];

        assertions = [
          {
            assertion = !(cfg.autostart.enable && (cfg.settings.openAtLogin or false) == true);
            message = "programs.vibe-desktop: autostart.enable and settings.openAtLogin = true would start the app twice; use one of them.";
          }
        ];
      }

      {
        # Also runs with no settings, to prune the keys of an earlier generation.
        home.activation.vibeDesktopConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          conf=${lib.escapeShellArg configFile}
          state=${lib.escapeShellArg stateFile}
          ${lib.optionalString (effectiveSettings == { }) ''[ -s "$state" ] || exit 0''}
          run mkdir -p "$(dirname "$conf")"
          if [ -s "$conf" ]; then current=$(cat "$conf"); else current='{}'; fi
          if [ -s "$state" ]; then old=$(cat "$state"); else old='{}'; fi
          merged=$(printf '%s' "$current" | ${lib.getExe pkgs.jq} \
            --argjson old "$old" --slurpfile new ${settingsFile} -f ${pruneFilter})
          if [ -z "''${DRY_RUN:-}" ]; then
            printf '%s\n' "$merged" > "$conf.tmp"
            cp ${settingsFile} "$state.tmp" && chmod 600 "$state.tmp"
            mv "$conf.tmp" "$conf" && mv "$state.tmp" "$state"
          fi
        '';
      }

      (lib.mkIf cfg.autostart.enable {
        xdg.configFile."autostart/vibe-desktop.desktop".text = ''
          [Desktop Entry]
          Type=Application
          Name=Vibe
          Icon=le-chat-desktop
          Exec=${lib.getExe cfg.finalPackage} --autostart
          Terminal=false
          X-GNOME-Autostart-enabled=true
        '';
      })

      (lib.mkIf cfg.defaultUrlHandler {
        xdg.mimeApps.defaultApplications."x-scheme-handler/lechat" = "ai.mistral.lechat.desktop.desktop";
      })
    ]
  );
}
