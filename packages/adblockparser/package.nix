# adblockparser, a parser and matcher for Adblock Plus filter rules. Not in
# nixpkgs; SpiderFoot imports it. Takes the caller's python package set.
{
  lib,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}:

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "adblockparser";
  version = "0.7";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "scrapinghub";
    repo = "adblockparser";
    tag = finalAttrs.version;
    hash = "sha256-3Wx/VmOCaEWWvhxKBqA+IBjp67rjqrDTaqpeXaIE8pQ=";
  };

  build-system = with python3Packages; [ setuptools ];

  nativeCheckInputs = with python3Packages; [ pytestCheckHook ];

  pythonImportsCheck = [ "adblockparser" ];

  passthru = {
    category = "Libraries";
    library = true;
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Parser and matcher for Adblock Plus filter rules";
    homepage = "https://github.com/scrapinghub/adblockparser";
    changelog = "https://github.com/scrapinghub/adblockparser/blob/${finalAttrs.version}/CHANGES.rst";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = lib.platforms.all;
  };
})
