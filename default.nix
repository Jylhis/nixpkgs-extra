# Non-flake entry point; flake.nix and nur.nix wrap it. Without arguments it
# uses the nixpkgs revision pinned in flake.lock.
let
  lock = builtins.fromJSON (builtins.readFile ./flake.lock);
  nixpkgs =
    let
      node = lock.nodes.nixpkgs.locked;
    in
    builtins.fetchTarball {
      url = "https://github.com/${node.owner}/${node.repo}/archive/${node.rev}.tar.gz";
      sha256 = node.narHash;
    };
in
{
  system ? builtins.currentSystem,
  pkgs ? import nixpkgs { inherit system; },
}:
let
  inherit (pkgs) lib;

  extraLib = import ./lib { inherit lib; };

  packagesFor = pkgs: import ./packages { inherit pkgs extraLib; };

  packageSet = packagesFor pkgs;

  overrideSet = import ./overrides { inherit lib; };
  overriddenPkgs = pkgs.extend overrideSet.overlay;

  # Modules are exported as paths, as NUR asks, so the module system
  # deduplicates one imported twice. Each imports modules/common.nix itself.
  discover =
    kind:
    let
      dir = ./modules + "/${kind}";
      names = lib.optionals (builtins.pathExists dir) (
        lib.attrNames (
          lib.filterAttrs (
            name: type:
            type == "directory" && ((builtins.readDir (dir + "/${name}"))."default.nix" or null) == "regular"
          ) (builtins.readDir dir)
        )
      );
    in
    lib.genAttrs names (name: dir + "/${name}/default.nix") // { default = dir + "/default.nix"; };
in
{
  lib = extraLib;
  inherit (packageSet) packages;
  # Only for callPackage-style access to internal helpers and tests.
  inherit (packageSet) scope;
  nixosModules = discover "nixos";
  homeModules = discover "home";
  # The overridden nixpkgs attributes, for checks and docs; consumers apply
  # overlays.overrides instead.
  overrides = lib.genAttrs overrideSet.names (name: overriddenPkgs.${name});
  overlays = {
    default = import ./overlays;
    overrides = import ./overlays/overrides.nix;
    # Needs numtide/llm-agents.nix's overlays.shared-nixpkgs applied first.
    llm-agents = import ./overlays/llm-agents.nix;
  };
}
