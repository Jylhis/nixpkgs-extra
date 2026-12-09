# LazyLibrarian: follows authors and fetches their ebooks, audiobooks, comics
# and magazines, with a web UI.
#
# Upstream is a source tree run as `python LazyLibrarian.py`, so it is copied
# to share/lazylibrarian and wrapped. version.py is "package" (upstream's
# switch for distro installs) and an empty unbundled.libs disables the
# unbundler, which would pip install under the store path. The wrapper
# defaults --datadir to the XDG data dir; a later --datadir overrides it.
#
# Upstream has no tags; the version is the one in pyproject.toml plus the
# commit date. calibre (ebook-convert, calibredb) and ffmpeg are optional
# runtime tools on the wrapper's PATH.
{
  lib,
  stdenvNoCC,
  fetchFromGitLab,
  fetchPypi,
  python3,
  makeWrapper,
  nix-update-script,
  calibre,
  ffmpeg-headless,
  calibreSupport ? true,
  ffmpegSupport ? true,
}:

let
  py = python3.pkgs;

  # Soulseek downloads (lazylibrarian/soulseek.py); not in nixpkgs.
  slskd-api = py.buildPythonPackage (finalAttrs: {
    pname = "slskd-api";
    version = "0.2.4";
    pyproject = true;

    # The sdist, not the GitHub tag: setuptools-git-versioning needs .git
    # to find the version.
    src = fetchPypi {
      pname = "slskd_api";
      inherit (finalAttrs) version;
      hash = "sha256-7jOSBGu5n4L05GLwQgtPEdwT2ai1hpZBu3h9IaLd09E=";
    };

    build-system = [
      py.setuptools
      py.setuptools-git-versioning
    ];
    dependencies = [ py.requests ];
    pythonImportsCheck = [ "slskd_api" ];
  });

  dependencies =
    ps: with ps; [
      apprise
      apscheduler
      beautifulsoup4
      cherrypy
      cherrypy-cors
      curl-cffi
      deluge-client
      googletrans
      html5lib
      httpagentparser
      httplib2
      irc
      iso639-lang
      langid
      lxml
      mako
      pillow
      pyopenssl
      pyparsing
      pypdf
      python-magic
      rapidfuzz
      requests
      slskd-api
      tzdata
      urllib3
      webencodings
      xmltodict
    ];

  pythonEnv = python3.withPackages dependencies;

  runtimePath =
    lib.optionals calibreSupport [ calibre ] ++ lib.optionals ffmpegSupport [ ffmpeg-headless ];
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "lazylibrarian";
  version = "2026.09.19-unstable-2026-12-07";

  src = fetchFromGitLab {
    owner = "LazyLibrarian";
    repo = "LazyLibrarian";
    rev = "6329e8c38f8974b43b96e99e85b68de186e7c053";
    hash = "sha256-G7boXGkohH54NU62ehI3Ac1FgF141bbVHJ+CCDvXdM8=";
  };

  nativeBuildInputs = [ makeWrapper ];

  postPatch = ''
    substituteInPlace lazylibrarian/version.py \
      --replace-fail 'LAZYLIBRARIAN_VERSION = "master"' 'LAZYLIBRARIAN_VERSION = "package"'
    echo '[]' > unbundled.libs
  '';

  dontBuild = true;

  strictDeps = true;
  __structuredAttrs = true;

  nativeCheckInputs = [
    py.pytestCheckHook
  ]
  ++ dependencies py
  ++ (with py; [
    mock
    pytest-order
  ]);

  doCheck = true;

  preCheck = ''
    export HOME=$(mktemp -d)
  '';

  enabledTestPaths = [ "unittests" ];

  disabledTestPaths = [
    # Crawls live image search engines and hangs without network.
    "unittests/test_icrawler.py"
  ];

  disabledTests = [
    # Looks an author up unmocked, so it needs network.
    "test_add_author_name_to_db_UnknownPerson"
    # Stale upstream: directparser now calls zlib.discoverDomains(), which the
    # test's FakeZlib lacks.
    "test_working_search_still_counts_results"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/lazylibrarian
    cp -r LazyLibrarian.py lazylibrarian lib data unbundled.libs \
      example.* example_* $out/share/lazylibrarian/

    makeWrapper ${pythonEnv.interpreter} $out/bin/lazylibrarian \
      --add-flags "$out/share/lazylibrarian/LazyLibrarian.py" \
      --add-flags '--datadir="''${XDG_DATA_HOME:-$HOME/.local/share}/lazylibrarian"' \
      ${lib.optionalString (runtimePath != [ ]) "--prefix PATH : ${lib.makeBinPath runtimePath}"}

    runHook postInstall
  '';

  doInstallCheck = true;
  postInstallCheck = ''
    HOME=$(mktemp -d) $out/bin/lazylibrarian --help > /dev/null
  '';

  passthru = {
    category = "Media";
    inherit pythonEnv;
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = {
    description = "Follows authors and downloads their ebooks, audiobooks and magazines";
    homepage = "https://lazylibrarian.gitlab.io/";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "lazylibrarian";
    platforms = lib.platforms.linux;
  };
})
