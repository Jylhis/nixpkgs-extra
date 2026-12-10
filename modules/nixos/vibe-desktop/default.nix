# Vibe Desktop, Mistral's Electron client. The package is unfree: allow it
# with nixpkgs.config.allowUnfreePredicate. The app keeps its sign-in in a
# Secret Service keyring, which this module does not enable.
{
  config,
  lib,
  extraPkgs,
  ...
}:
let
  cfg = config.programs.vibe-desktop;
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
  };

  config = lib.mkIf cfg.enable {
    programs.vibe-desktop.finalPackage =
      if cfg.commandLineArgs == [ ] then
        cfg.package
      else
        cfg.package.override { commandLineArgs = lib.escapeShellArgs cfg.commandLineArgs; };

    environment.systemPackages = [ cfg.finalPackage ];
  };
}
