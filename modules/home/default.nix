# Every Home Manager module in this directory, exported as homeModules.default.
let
  entries = builtins.readDir ./.;
  names = builtins.filter (
    name:
    entries.${name} == "directory"
    && ((builtins.readDir (./. + "/${name}"))."default.nix" or null) == "regular"
  ) (builtins.attrNames entries);
in
{
  imports = map (name: ./. + "/${name}/default.nix") names;
}
