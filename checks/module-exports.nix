# NUR asks for modules exported as paths, so a module imported twice is
# deduplicated by its path.
{ pkgs, repo, ... }:
let
  inherit (pkgs) lib;
  notPaths =
    kind:
    map (name: "${kind}Modules.${name}") (
      lib.attrNames (lib.filterAttrs (_: m: !builtins.isPath m) repo."${kind}Modules")
    );
  bad = notPaths "nixos" ++ notPaths "home";
in
if bad != [ ] then
  throw "modules not exported as paths: ${lib.concatStringsSep ", " bad}"
else
  pkgs.runCommand "module-exports" { } "touch $out"
