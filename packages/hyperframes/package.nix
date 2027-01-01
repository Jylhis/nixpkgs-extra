# HyperFrames CLI: compose videos as HTML and render them to MP4. Not in
# nixpkgs. Upstream builds it in a bun monorepo; this takes the published
# npm bundle, whose package.json lists its runtime dependencies, with a
# lockfile generated for them (package-lock.json here). The wrapper points
# it at nixpkgs' ffmpeg and Playwright's chrome-headless-shell instead of
# the browser it would download.
{
  lib,
  buildNpmPackage,
  fetchurl,
  makeWrapper,
  jq,
  ffmpeg,
  playwright-driver,
}:

let
  headlessShell = playwright-driver.components.chromium-headless-shell;
in
buildNpmPackage (finalAttrs: {
  pname = "hyperframes";
  version = "0.10.85";

  src = fetchurl {
    url = "https://registry.npmjs.org/hyperframes/-/hyperframes-${finalAttrs.version}.tgz";
    hash = "sha256-EjBydu5kipcNxareXiOOSaVXsKm9uMrssQ3XrwoB4dY=";
  };

  sourceRoot = "package";

  npmDepsHash = "sha256-HouLG0BwH95T9J1fhTDL9j2vcaEzlNUdf6MxlctnJ7s=";

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ makeWrapper ];

  # The published package.json keeps the monorepo's devDependencies
  # (workspace:* entries npm can't resolve) and its build scripts. jq by
  # path: the dependency fetcher runs this hook without nativeBuildInputs.
  postPatch = ''
    ${lib.getExe jq} 'del(.devDependencies) | del(.scripts)' package.json > package.json.new
    mv package.json.new package.json
    cp ${./package-lock.json} package-lock.json
  '';

  dontNpmBuild = true;

  # Defaults only: the caller's environment still wins. The CLI would
  # otherwise update itself with `npm install -g` and install optional
  # packages into its own (read-only) directory.
  postInstall = ''
    for bin in hyperframes hyperframes-localize-fonts; do
      wrapProgram $out/bin/$bin \
        --set-default HYPERFRAMES_NO_AUTO_INSTALL 1 \
        --set-default HYPERFRAMES_NO_OPTIONAL_INSTALL 1 \
        --set-default HYPERFRAMES_FFMPEG_PATH ${lib.getExe' ffmpeg "ffmpeg"} \
        --set-default HYPERFRAMES_FFPROBE_PATH ${lib.getExe' ffmpeg "ffprobe"} \
        --set-default PRODUCER_HEADLESS_SHELL_PATH \
          ${headlessShell}/chrome-headless-shell-linux64/chrome-headless-shell
    done
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$(mktemp -d) HYPERFRAMES_NO_UPDATE_CHECK=1 $out/bin/hyperframes --version | grep -F ${finalAttrs.version}
    runHook postInstallCheck
  '';

  passthru = {
    category = "Media";
    # No updateScript: a bump must regenerate package-lock.json from the new
    # package.json with its devDependencies removed (`npm install
    # --package-lock-only --ignore-scripts`), which nix-update can't do.
  };

  meta = {
    description = "Write videos as HTML and render them to MP4";
    homepage = "https://hyperframes.heygen.com";
    changelog = "https://github.com/heygen-com/hyperframes/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    # The npm bundle is compiled JavaScript; esbuild and sharp ship
    # prebuilt native binaries through optional dependencies.
    sourceProvenance = with lib.sourceTypes; [
      binaryBytecode
      binaryNativeCode
    ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "hyperframes";
    platforms = [ "x86_64-linux" ];
  };
})
