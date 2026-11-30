# Imported by every module: this repo's packages, built against the module's
# own pkgs, as `extraPkgs`, so `package` options have a default without the
# overlay.
{ pkgs, ... }:
let
  extraLib = import ../lib { inherit (pkgs) lib; };
in
{
  _module.args = {
    extraPkgs = (import ../packages { inherit pkgs extraLib; }).packages;
    inherit extraLib;
  };
}
