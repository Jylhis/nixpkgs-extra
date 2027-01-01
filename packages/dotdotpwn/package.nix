# DotDotPwn, a directory traversal fuzzer for HTTP and FTP servers, web
# URLs and payloads. Its TFTP module needs the CPAN TFTP module, which
# nixpkgs lacks, so `-m tftp` is unsupported. Not in nixpkgs. Its last release (3.0.2, 2016) has
# no tag, so this follows the master branch. Upstream runs it from its
# checkout; the module and data paths point into the store here.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  perl,
  perlPackages,
  nmap,
  nix-update-script,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "dotdotpwn";
  version = "3.0.2-unstable-2022-09-28";

  src = fetchFromGitHub {
    owner = "wireghoul";
    repo = "dotdotpwn";
    rev = "1d3af99d7de1ab7f2a321934891ecd3ff1a02734";
    hash = "sha256-i2fPrS+xvQoOr4EPQQ2Bz/ySNHzUlqQ4FZh2qthKGaM=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ perl ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/dotdotpwn
    mkdir -p $share
    cp -r DotDotPwn $share/
    install -Dm755 dotdotpwn.pl $share/dotdotpwn.pl

    # Modules and the user agent list load from the working directory
    # upstream; reports stay relative (Reports/), created when missing
    # instead of silently not written.
    substituteInPlace $share/dotdotpwn.pl \
      --replace-fail "use lib qw(.);" "use lib qw($share);" \
      --replace-fail 'open(REPORT , ">$report");' \
        'mkdir "Reports" unless -d "Reports"; open(REPORT , ">$report") or die "[-] Cannot write $report: $!\n";'
    substituteInPlace $share/DotDotPwn/HTTP.pm $share/DotDotPwn/HTTP_Url.pm \
      --replace-fail '"DotDotPwn/User-Agents.txt"' "\"$share/DotDotPwn/User-Agents.txt\""

    makeWrapper ${lib.getExe perl} $out/bin/dotdotpwn \
      --add-flags $share/dotdotpwn.pl \
      --set PERL5LIB ${
        perlPackages.makeFullPerlPath (
          with perlPackages;
          [
            IOSocketSSL
            LWP
            LWPProtocolHttps
          ]
        )
      } \
      --suffix PATH : ${lib.makeBinPath [ nmap ]}

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/dotdotpwn 2>&1 | grep -q "Usage:"
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
  };

  meta = {
    description = "Directory traversal fuzzer for HTTP and FTP servers";
    homepage = "https://github.com/wireghoul/dotdotpwn";
    changelog = "https://github.com/wireghoul/dotdotpwn/blob/${finalAttrs.src.rev}/CHANGELOG.txt";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "dotdotpwn";
    platforms = lib.platforms.unix;
  };
})
