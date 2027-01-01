# SpiderFoot, an OSINT automation tool with 200+ modules, a web UI (sf) and
# a CLI client (sfcli). Not in nixpkgs. The last release (4.0) predates a
# year of fixes on master and pins library versions nixpkgs no longer has;
# this follows master, whose code runs on the current versions. Scan data
# goes to $SPIDERFOOT_DATA (default ~/.spiderfoot).
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  python3,
  adblockparser,
  nix-update-script,
}:

let
  python = python3.withPackages (
    ps:
    with ps;
    [
      beautifulsoup4
      cherrypy
      cherrypy-cors
      cryptography
      dnspython
      exifread
      ipwhois
      lxml
      mako
      netaddr
      networkx
      openpyxl
      phonenumbers
      publicsuffixlist
      pyopenssl
      pypdf
      pysocks
      python-docx
      python-pptx
      python-whois
      pyyaml
      requests
      secure
    ]
    ++ [ (adblockparser.override { python3Packages = ps; }) ]
  );
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spiderfoot";
  version = "4.0-unstable-2023-11-05";

  src = fetchFromGitHub {
    owner = "smicallef";
    repo = "spiderfoot";
    rev = "0f815a203afebf05c98b605dba5cf0475a0ee5fd";
    hash = "sha256-LsaLgz+tZyTUBLxa7FoJusGgMa3sgLUMZMVPZUpvWdY=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ makeWrapper ];

  # Upstream pins library versions from 2022-2023; these patches port the
  # code to the versions nixpkgs has.
  # PyPDF2 is insecure and unmaintained in nixpkgs: pypdf is its successor
  # under a new name. secure 1.0 dropped the per-framework helpers; its
  # headers are a plain dict.
  postPatch = ''
    substituteInPlace modules/sfp_filemeta.py \
      --replace-fail "import PyPDF2" "import pypdf" \
      --replace-fail "PyPDF2.PdfFileReader(raw, strict=False)" "pypdf.PdfReader(raw, strict=False)" \
      --replace-fail "pdf.getDocumentInfo()" "pdf.metadata" \
      --replace-fail "PyPDF2.generic.NullObject" "pypdf.generic.NullObject"
    # secure 0.3 sent X-Frame-Options, X-Content-Type-Options and HSTS by
    # default; 1.0 sends only what is passed, so pass them explicitly.
    substituteInPlace sfwebui.py \
      --replace-fail "secure_headers.framework.cherrypy()" "list(secure_headers.headers.items())" \
      --replace-fail "secure_headers = secure.Secure(" "secure_headers = secure.Secure(
                hsts=secure.StrictTransportSecurity(),
                xcto=secure.XContentTypeOptions(),
                xfo=secure.XFrameOptions().sameorigin(),"
    # netaddr 1.0 removed IPAddress.is_private(). "Not globally routable"
    # is the closest standard-library check: netaddr 0.x also counted
    # shared address space (100.64.0.0/10) as private, which is_private
    # does not. ssl.wrap_socket() is gone since Python 3.12; the context
    # keeps its no-verification behaviour and adds SNI.
    substituteInPlace sflib.py \
      --replace-fail "import hashlib" $'import hashlib\nimport ipaddress' \
      --replace-fail "netaddr.IPAddress(ip).is_private()" "not ipaddress.ip_address(str(ip)).is_global" \
      --replace-fail "netaddr.IPAddress(host).is_private()" "not ipaddress.ip_address(str(host)).is_global" \
      --replace-fail "sock = ssl.wrap_socket(s)" "ctx = ssl.create_default_context()
            ctx.check_hostname = False
            ctx.verify_mode = ssl.CERT_NONE
            sock = ctx.wrap_socket(s, server_hostname=host)"
  '';

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/spiderfoot
    mkdir -p $share
    cp -r correlations modules spiderfoot sf.py sfcli.py sflib.py sfscan.py sfwebui.py $share/

    # The web UI loads its Mako templates relative to the working
    # directory; sf.py takes no file arguments, so changing it is safe.
    makeWrapper ${python.interpreter} $out/bin/spiderfoot \
      --chdir $share \
      --add-flags $share/sf.py
    makeWrapper ${python.interpreter} $out/bin/spiderfoot-cli \
      --add-flags $share/sfcli.py

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$(mktemp -d)
    $out/bin/spiderfoot --help | grep -q -- -l
    $out/bin/spiderfoot -M | grep -q sfp_dnsresolve
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = {
    description = "OSINT automation tool that collects intelligence about a target";
    homepage = "https://github.com/smicallef/spiderfoot";
    changelog = "https://github.com/smicallef/spiderfoot/commits/master";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "spiderfoot";
    platforms = lib.platforms.unix;
  };
})
