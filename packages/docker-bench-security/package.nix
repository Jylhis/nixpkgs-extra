# Docker Bench for Security, the CIS Docker Benchmark checks as a shell
# script. Not in nixpkgs. Upstream runs it from its checkout; here the
# library and test paths point into the store, so it runs from any
# directory. The docker CLI is the caller's (it must reach their daemon).
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  bashNonInteractive,
  coreutils,
  findutils,
  gawk,
  getent,
  gnugrep,
  gnused,
  iproute2,
  jq,
  procps,
  util-linux,
  nix-update-script,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "docker-bench-security";
  version = "1.6.1";

  src = fetchFromGitHub {
    owner = "docker";
    repo = "docker-bench-security";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7emzXE+nI+KOu5msyUYk2MLsBe9wXfImd7rBT56b/p4=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ makeWrapper ];
  # For patchShebangs: with strictDeps it looks only at buildInputs.
  buildInputs = [ bashNonInteractive ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share=$out/share/docker-bench-security
    mkdir -p $share
    cp -r functions tests $share/
    install -Dm755 docker-bench-security.sh $share/docker-bench-security.sh

    # Upstream sources its libraries and tests relative to the working
    # directory; the log directory stays relative (log/, or -l FILE).
    substituteInPlace $share/docker-bench-security.sh \
      --replace-fail ". ./functions/" ". $share/functions/" \
      --replace-fail "for test in tests/*.sh; do" "for test in $share/tests/*.sh; do" \
      --replace-fail '. ./"$test"' '. "$test"' \
      --replace-fail 'p;}" functions/functions_lib.sh' 'p;}" '"$share"'/functions/functions_lib.sh'
    sed -i "s/^version='.*'/version='${finalAttrs.version}'/" $share/docker-bench-security.sh

    makeWrapper $share/docker-bench-security.sh $out/bin/docker-bench-security \
      --suffix PATH : ${
        lib.makeBinPath [
          coreutils
          findutils
          gawk
          getent
          gnugrep
          gnused
          iproute2
          jq
          procps
          util-linux
        ]
      }

    runHook postInstall
  '';

  # The script needs a reachable Docker daemon before it does anything, so
  # the check stops at parsing every file it sources.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    for f in $out/share/docker-bench-security/{docker-bench-security.sh,functions/*.sh,tests/*.sh}; do
      bash -n "$f"
    done
    script=$out/share/docker-bench-security/docker-bench-security.sh
    head -1 $script | grep -q '^#!/nix/store/'
    grep -q "^version='${finalAttrs.version}'" $script
    ! grep -q ' functions/functions_lib.sh' $script
    runHook postInstallCheck
  '';

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Checks for common best practices around deploying Docker containers in production";
    homepage = "https://github.com/docker/docker-bench-security";
    changelog = "https://github.com/docker/docker-bench-security/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "docker-bench-security";
    platforms = lib.platforms.linux;
  };
})
