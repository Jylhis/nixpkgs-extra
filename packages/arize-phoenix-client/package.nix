# Arize Phoenix Python client (`phoenix.client`), from the pure-Python wheel.
#
# Not in nixpkgs. Takes the caller's python package set
# so any interpreter can add it: `python3.withPackages (ps: [ (callPackage
# ../arize-phoenix-client { python3Packages = ps; }) ])`.
{
  lib,
  fetchPypi,
  python3Packages,
  nix-update-script,
}:

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "arize-phoenix-client";
  version = "3.8.0";
  format = "wheel";

  src = fetchPypi {
    pname = "arize_phoenix_client";
    inherit (finalAttrs) version;
    format = "wheel";
    dist = "py3";
    python = "py3";
    hash = "sha256-N5+buTfw7k1C1ER+ZZ4qAk0X8rpGnId+N/cPkJ7LUrg=";
  };

  dependencies = with python3Packages; [
    httpx
    openinference-instrumentation
    openinference-semantic-conventions
    opentelemetry-exporter-otlp
    opentelemetry-sdk
    tqdm
    typing-extensions
  ];

  # Upstream floors sit a little above the pinned nixpkgs set.
  dontCheckRuntimeDeps = true;
  doCheck = false;
  pythonImportsCheck = [ "phoenix.client" ];

  passthru = {
    category = "Observability";
    library = true;
    updateScript = nix-update-script {
      extraArgs = [
        "--url"
        "mirror://pypi/a/arize_phoenix_client"
      ];
    };
  };

  meta = {
    description = "Client for the Arize Phoenix LLM observability API";
    homepage = "https://github.com/Arize-ai/phoenix/tree/main/packages/phoenix-client";
    license = lib.licenses.elastic20;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = lib.platforms.all;
  };
})
