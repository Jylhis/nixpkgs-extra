# Every NixOS module in this directory, exported as nixosModules.default.
let
  entries = builtins.readDir ./.;
  names = builtins.filter (
    name: entries.${name} == "directory" && builtins.pathExists (./. + "/${name}/default.nix")
  ) (builtins.attrNames entries);
in
{
  imports = map (name: ./. + "/${name}") names;
}
