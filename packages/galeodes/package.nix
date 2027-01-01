# Galeodes, QeeqBox's Selenium helper that opens pages in a browser and
# captures them. Not in nixpkgs; social-analyzer imports it. Built from the
# PyPI sdist: the project tags no releases.
{
  lib,
  fetchPypi,
  python3Packages,
  chromedriver,
  chromium,
  geckodriver,
  nix-update-script,
}:

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "galeodes";
  version = "0.7";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-MeqDmriXT9UrLi6fIw2EaD8VsKHQ4zbYtmjf8sojVr8=";
  };

  build-system = with python3Packages; [ setuptools ];

  # The project downloads a driver into its own (read-only) package
  # directory on first use, accepts only mode 755 files, and fetches a
  # ChromeDriver that no longer exists for current Chrome. Use the nixpkgs
  # drivers instead, and Chromium as the default Chrome browser.
  postPatch = ''
    substituteInPlace galeodes/galeodes.py \
      --replace-fail 'or path.join(path.dirname(path.realpath(__file__)),"drivers")' \
        'or path.join(__import__("tempfile").gettempdir(),"galeodes")' \
      --replace-fail 'temp_chrome = path.join(path.dirname(path.realpath(__file__)),"drivers","chromedriver")' \
        'temp_chrome = "${lib.getExe chromedriver}"' \
      --replace-fail 'temp_firefox = path.join(path.dirname(path.realpath(__file__)),"drivers","geckodriver")' \
        'temp_firefox = "${lib.getExe geckodriver}"' \
      --replace-fail "str(oct(stat(temp_chrome)[ST_MODE])[-3:]) == '755'" "True" \
      --replace-fail "str(oct(stat(temp_firefox)[ST_MODE])[-3:]) == '755'" "True" \
      --replace-fail "web_options= chromeoptions()" \
        "web_options= chromeoptions(); web_options.binary_location = '${lib.getExe chromium}'"
  '';

  dependencies = with python3Packages; [
    pillow
    requests
    selenium
  ];

  pythonImportsCheck = [ "galeodes" ];

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Selenium helper that opens pages in a browser and captures them";
    homepage = "https://github.com/qeeqbox/galeodes";
    changelog = "https://pypi.org/project/galeodes/${finalAttrs.version}/";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "galeodes";
    platforms = lib.platforms.linux;
  };
})
