# ParamSpider, which mines URL parameters from the Wayback Machine archive.
# Not in nixpkgs.
{
  lib,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "paramspider";
  version = "1.0.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "devanshbatham";
    repo = "ParamSpider";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tfk4cgpX+nXPb7N2qO1o6++d9R0El1NJVvklE+yGrrk=";
  };

  # setup.py carries a stale version string.
  postPatch = ''
    substituteInPlace setup.py \
      --replace-fail "version='0.1.0'" "version='${finalAttrs.version}'"
  '';

  build-system = with python3Packages; [ setuptools ];

  dependencies = with python3Packages; [
    colorama
    requests
  ];

  pythonImportsCheck = [ "paramspider" ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/paramspider --help | grep -q -- --domain
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Mine URL parameters from web archives";
    homepage = "https://github.com/devanshbatham/ParamSpider";
    changelog = "https://github.com/devanshbatham/ParamSpider/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "paramspider";
    platforms = lib.platforms.all;
  };
})
