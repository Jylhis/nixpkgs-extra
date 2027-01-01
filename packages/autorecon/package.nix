# AutoRecon, a multi-threaded network reconnaissance tool that runs port
# scans and then service-specific enumeration. Not in nixpkgs. Upstream tags
# no releases, so this follows the main branch. nmap is on PATH because
# every scan starts with it; the other tools its plugins call are the
# caller's to provide (AutoRecon reports the missing ones).
{
  lib,
  fetchFromGitHub,
  python3Packages,
  nmap,
  writableTmpDirAsHomeHook,
  nix-update-script,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "autorecon";
  version = "2.0.36-unstable-2026-11-03";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Tib3rius";
    repo = "AutoRecon";
    rev = "bf40763dcc58f547680645616b1ee4155baf2e7a";
    hash = "sha256-t/Iv0W1qePbMyCRa/zr86WunfSKBX2Jjsuggf3WqC/I=";
  };

  build-system = with python3Packages; [ poetry-core ];

  dependencies = with python3Packages; [
    colorama
    impacket
    platformdirs
    psutil
    requests
    toml
    unidecode
  ];

  # The first run copies the default config, plugins and wordlists out of
  # the package; copied with their store permissions they would stay
  # read-only, so users could neither edit nor remove them.
  postPatch = ''
    substituteInPlace autorecon/main.py \
      --replace-fail "shutil.copy(" "shutil.copyfile(" \
      --replace-fail "shutil.copytree(" "_copytree(" \
      --replace-fail "if not os.path.exists(config['config_dir']):" \
        $'def _copytree(s, d): shutil.copytree(s, d, copy_function=shutil.copyfile); [os.chmod(r, 0o755) for r, _, _ in os.walk(d)]\n\nif not os.path.exists(config[\'config_dir\']):'
  '';

  pythonRelaxDeps = [
    "impacket"
    "psutil"
  ];

  makeWrapperArgs = [
    "--suffix"
    "PATH"
    ":"
    (lib.makeBinPath [ nmap ])
  ];

  pythonImportsCheck = [ "autorecon" ];

  # The first run copies the default config and plugins under $HOME.
  nativeInstallCheckInputs = [ writableTmpDirAsHomeHook ];
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/autorecon --version | grep -F 2.0.36
    $out/bin/autorecon --list port | grep -q top-tcp-ports
    test -w "$HOME/.config/AutoRecon/config.toml"
    test -w "$(find "$HOME/.local/share/AutoRecon" -mindepth 1 -type d | head -1)"
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = {
    description = "Multi-threaded network reconnaissance tool that automates service enumeration";
    homepage = "https://github.com/Tib3rius/AutoRecon";
    changelog = "https://github.com/Tib3rius/AutoRecon/commits/main";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "autorecon";
    platforms = lib.platforms.linux;
  };
})
