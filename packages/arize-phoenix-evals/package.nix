# Arize Phoenix evaluation library (`phoenix.evals`), from the pure-Python
# wheel. Not in nixpkgs. Takes the caller's python package set; see
# ../arize-phoenix-client for the consumption pattern.
{
  lib,
  fetchPypi,
  python3Packages,
  nix-update-script,
}:

let
  # nixpkgs ships openinference-semantic-conventions 0.1.32; evals needs the
  # span kinds added in 0.1.41 and arize-phoenix asks for 0.1.46. The
  # instrumentation's 0.1.57 tests fail against that, and arize-phoenix asks
  # for 0.1.60. Each pin applies only while the caller's set is older.
  pins = {
    openinference-semantic-conventions = {
      version = "0.1.48";
      hash = "sha256-n6ZCoMF7joxrImgVPLAsF94OEBWZi+AV8jhMeZl/Dys=";
    };
    openinference-instrumentation = {
      version = "0.1.84";
      hash = "sha256-n6ZCoMF7joxrImgVPLAsF94OEBWZi+AV8jhMeZl/Dys=";
    };
  };

  pythonOverrides =
    _: prev:
    lib.mapAttrs (
      name: pin:
      if lib.versionOlder prev.${name}.version pin.version then
        prev.${name}.overridePythonAttrs (old: {
          inherit (pin) version;
          src = old.src.override {
            tag = "python-${name}-v${pin.version}";
            inherit (pin) hash;
          };
        })
      else
        prev.${name}
    ) pins;

  py = python3Packages.overrideScope pythonOverrides;
in
py.buildPythonPackage (finalAttrs: {
  pname = "arize-phoenix-evals";
  version = "3.10.0";
  format = "wheel";

  src = fetchPypi {
    pname = "arize_phoenix_evals";
    inherit (finalAttrs) version;
    format = "wheel";
    dist = "py3";
    python = "py3";
    hash = "sha256-ZUiyuNJY5zHQu3F6HQWu9SvxPBoDn1ifgM9OvDqDRgw=";
  };

  dependencies = with py; [
    jsonpath-ng
    openinference-instrumentation
    openinference-semantic-conventions
    opentelemetry-api
    pandas
    pydantic
    pystache
    tqdm
    typing-extensions
  ];

  dontCheckRuntimeDeps = true;
  doCheck = false;
  pythonImportsCheck = [ "phoenix.evals" ];

  passthru = {
    category = "Observability";
    library = true;
    inherit pythonOverrides;
    updateScript = nix-update-script {
      extraArgs = [
        "--url"
        "mirror://pypi/a/arize_phoenix_evals"
      ];
    };
  };

  meta = {
    description = "LLM evaluation tools from Arize Phoenix";
    homepage = "https://github.com/Arize-ai/phoenix/tree/main/packages/phoenix-evals";
    license = lib.licenses.elastic20;
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = lib.platforms.all;
  };
})
