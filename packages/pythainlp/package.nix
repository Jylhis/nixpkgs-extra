# PyThaiNLP, the Thai natural language processing library, built from the
# tagged source with its core (dictionary-based) features. The optional ML
# engines behind extras stay out. Takes the caller's python package set, so
# an interpreter can include it: `python3.withPackages (ps: [ (callPackage
# ../pythainlp { python3Packages = ps; }) ])`.
{
  lib,
  fetchFromGitHub,
  python3Packages,
  writableTmpDirAsHomeHook,
  nix-update-script,
}:

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "pythainlp";
  version = "5.4.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "PyThaiNLP";
    repo = "pythainlp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uUxs63pSmWjLUku6ITuSFnadyPdZoY15K7fH2vyQ6Ko=";
  };

  build-system = with python3Packages; [ hatchling ];

  dependencies = lib.optionals (python3Packages.pythonOlder "3.11") [
    python3Packages.importlib-resources
  ];

  # Importing pythainlp creates its data directory under $HOME.
  nativeCheckInputs = [
    python3Packages.pytestCheckHook
    writableTmpDirAsHomeHook
  ];

  # The core suite needs no optional dependency. Output capture is off: a
  # test closes the captured stream, which crashes pytest at exit.
  enabledTestPaths = [ "tests/core" ];
  pytestFlags = [ "--capture=no" ];

  disabledTests = [
    # Download corpora (taggers, n-gram models) from the network.
    "test_bigram"
    "test_trigram"
    "test_unigram"
    "test_perceptron_tagger"
    "TagTestCase and test_pos_tag"
    "CorpusTestCase and test_corpus"
  ];

  pythonImportsCheck = [
    "pythainlp"
    "pythainlp.tokenize"
  ];

  passthru = {
    category = "Libraries";
    library = true;
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Thai natural language processing library";
    homepage = "https://pythainlp.org";
    changelog = "https://github.com/PyThaiNLP/pythainlp/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "thainlp";
    platforms = lib.platforms.all;
  };
})
