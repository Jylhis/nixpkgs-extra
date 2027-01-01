# Social Analyzer, which looks a username up across 1000+ social media
# sites and rates each match. Not in nixpkgs. Built from the PyPI sdist,
# the only release artifact: the repository tags no releases and keeps the
# Python package tree only in the sdist.
{
  lib,
  fetchPypi,
  python3Packages,
  galeodes,
  nix-update-script,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "social-analyzer";
  version = "0.45";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-GYHnHQXXx4DwFpevWGaB1nsAMI4JEviimaSfoZk2NqM=";
  };

  build-system = with python3Packages; [ setuptools ];

  dependencies =
    (with python3Packages; [
      beautifulsoup4
      langdetect
      lxml
      requests
      termcolor
      tld
    ])
    ++ [ (galeodes.override { inherit python3Packages; }) ];

  # The import name has a dash, so pythonImportsCheck can't name it.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/social-analyzer --help | grep -q -- --username
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Find a person's profile across social media websites by username";
    homepage = "https://github.com/qeeqbox/social-analyzer";
    changelog = "https://pypi.org/project/social-analyzer/${finalAttrs.version}/";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "social-analyzer";
    platforms = lib.platforms.linux;
  };
})
