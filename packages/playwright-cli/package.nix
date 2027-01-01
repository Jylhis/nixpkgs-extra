# Playwright CLI (npm @playwright/cli), browser automation commands for
# coding agents. Not in nixpkgs. It needs the exact playwright-core build its
# lockfile pins (internal cli-client modules), so nixpkgs' playwright-driver
# can't stand in; the browser is nixpkgs' Chromium, passed through the CLI's
# own executable-path setting instead of a downloaded build.
{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  chromium,
  nix-update-script,
}:

buildNpmPackage (finalAttrs: {
  pname = "playwright-cli";
  version = "0.1.27";

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "playwright-cli";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Fmw8u25KkRBaBfHDe6O3ZXbTGQ8Gd+Y4aEz/0Z/xe9s=";
  };

  npmDepsHash = "sha256-534jscCnU71BM4rsi2A2rfrL10HJPu8Chf6QjgxFjpU=";

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ makeWrapper ];

  env.PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";

  dontNpmBuild = true;

  # Defaults only: the caller's environment still wins. The executable
  # path outranks config files and applies to any `--browser`, so to use a
  # browser other than Chromium set PLAYWRIGHT_MCP_EXECUTABLE_PATH to an
  # empty value (or to that browser). NO_UPDATE_NOTIFIER stops the daily
  # `npm view` update check.
  postInstall = ''
    wrapProgram $out/bin/playwright-cli \
      --set-default PLAYWRIGHT_MCP_EXECUTABLE_PATH ${lib.getExe chromium} \
      --set-default PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD 1 \
      --set-default NO_UPDATE_NOTIFIER 1
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME=$(mktemp -d) $out/bin/playwright-cli --help | grep -q open
    runHook postInstallCheck
  '';

  passthru = {
    category = "AI tools";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Playwright command-line interface for browser automation by coding agents";
    homepage = "https://github.com/microsoft/playwright-cli";
    changelog = "https://github.com/microsoft/playwright-cli/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "playwright-cli";
    platforms = lib.platforms.linux;
  };
})
