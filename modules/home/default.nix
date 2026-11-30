# Every Home Manager module in this directory, exported as homeModules.default.
let
  entries = builtins.readDir ./.;
  names = builtins.filter (
    name: entries.${name} == "directory" && builtins.pathExists (./. + "/${name}/default.nix")
  ) (builtins.attrNames entries);
in
{
  imports = map (name: ./. + "/${name}") names;
}
