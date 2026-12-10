{
  lib,
  pkgs,
  module,
  testLib,
  ...
}:
let
  inherit (testLib)
    evalNixos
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

  off = evalNixos [ module ];
  on = evalNixos [
    module
    {
      programs.vibe-desktop = {
        enable = true;
        package = stub;
      };
    }
  ];
  withArgs = evalNixos [
    module
    {
      programs.vibe-desktop = {
        enable = true;
        package = stub;
        commandLineArgs = [
          "--flag"
          "two words"
        ];
      };
    }
  ];
in
runCases "nixos-vibe-desktop" {
  off-by-default = allOf [
    (expect (!off.programs.vibe-desktop.enable) "enabled without enable = true")
    (expect (
      !(lib.any (p: (p.name or "") == "vibe-desktop") off.environment.systemPackages)
    ) "package installed while disabled")
  ];
  installs-package = allOf [
    (noFailedAssertions on)
    (expect (builtins.elem on.programs.vibe-desktop.finalPackage on.environment.systemPackages) "final package not in systemPackages")
    (expect (on.programs.vibe-desktop.finalPackage == stub) "package changed without arguments")
  ];
  arguments-applied = allOf [
    (expect (builtins.elem withArgs.programs.vibe-desktop.finalPackage withArgs.environment.systemPackages) "overridden package not in systemPackages")
    (expect (lib.hasInfix "echo --flag 'two words'" withArgs.programs.vibe-desktop.finalPackage.text) "arguments not shell-escaped into the package")
  ];
}
