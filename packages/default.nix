# Every packages/<name>/package.nix, called from one scope that holds all of
# them plus a few helpers, so a package asks for another by naming it as an
# argument.
{
  pkgs,
  # The overlay passes prev.lib: the package names below must be computable
  # without `final`, whose attribute set depends on them.
  lib ? pkgs.lib,
  extraLib,
}:
let

  # Built for other packages here, never exported: they would shadow nixpkgs
  # attributes or are helpers (haxe-lib; haxe-hxcpp, also used by
  # overrides/haxePackages.nix; openhands-python, the Python env of
  # openhands; gz-tools, whose nixpkgs build lacks the install dirs and
  # setup hook that gz-transport, gz-fuel-tools and sdformat need). Static,
  # because the overlay must know the attribute names without evaluating any
  # package.
  internal = [
    "libwebsockets_4_5"
    "haxe-lib"
    "haxe-hxcpp"
    "openhands-python"
    "gz-tools"
  ];

  names = lib.attrNames (
    lib.filterAttrs (
      name: type:
      type == "directory" && ((builtins.readDir (./. + "/${name}"))."package.nix" or null) == "regular"
    ) (builtins.readDir ./.)
  );

  scope = lib.makeScope pkgs.newScope (
    self:
    {
      # nixpkgs' lib with this repo's maintainers merged in, so package meta
      # reads `with lib.maintainers; [ jylhis ]` as it would upstream.
      lib = lib.extend (
        _: prev: {
          maintainers = prev.maintainers // extraLib.maintainers;
        }
      );
    }
    // lib.genAttrs names (name: self.callPackage (./. + "/${name}/package.nix") { })
  );
in
{
  inherit scope;
  packages = lib.genAttrs (lib.subtractLists internal names) (name: scope.${name});
}
