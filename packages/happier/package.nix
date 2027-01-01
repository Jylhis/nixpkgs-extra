# Happier (npm @happier-dev/cli), the CLI and background daemon that mirror
# Claude Code, Codex and other coding agents to the Happier mobile, web and
# desktop apps, end-to-end encrypted. Not in nixpkgs.
#
# Built from the published npm tarball: it carries the compiled dist/ and the
# workspace packages of the upstream yarn monorepo as bundledDependencies,
# which a source build would need the whole monorepo lockfile (Expo, React
# Native) to rebuild. The tarball ships no lockfile, so package-lock.json
# next to this file locks the remaining registry dependencies. The bundled
# packages are not on the registry, so nix-update's --generate-lockfile
# can't make it: after a bump, regenerate it with
# `npm install --package-lock-only --ignore-scripts` on the package.json that
# postPatch produces (`nix build .#happier.src`, unpack, apply the jq filter).
{
  lib,
  buildNpmPackage,
  fetchurl,
  jq,
  makeWrapper,
  nodejs,
  python3,
  ripgrep,
  difftastic,
  zellij,
  versionCheckHook,
  nix-update-script,
}:

let
  # Workspace packages upstream vendors into the tarball. They are not on the
  # registry, so they stay out of the lockfile and are copied back after the
  # npm install.
  bundled = [
    "@happier-dev/agents"
    "@happier-dev/cli-common"
    "@happier-dev/connection-supervisor"
    "@happier-dev/protocol"
    "@happier-dev/transfers"
    "@happier-dev/release-runtime"
    "tweetnacl"
  ];
in
buildNpmPackage (finalAttrs: {
  pname = "happier";
  version = "0.2.29";

  src = fetchurl {
    url = "https://registry.npmjs.org/@happier-dev/cli/-/cli-${finalAttrs.version}.tgz";
    hash = "sha256-NJTk992IbwJ4OJ6MPG1oDOchIVuRQ0nFe2ssZCko23w=";
  };

  npmDepsHash = "sha256-xYrW0W6M6XOpTMdlPF1qKccguGLnCkWMmxRTc4S4mzk=";
  npmDepsFetcherVersion = 2;

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [
    makeWrapper
    python3
  ];

  # Move the bundled packages aside and drop them from package.json, so npm
  # installs only what the lockfile pins. Upstream pins a few transitive
  # versions with yarn `resolutions`; npm reads the same pins as `overrides`.
  postPatch = ''
    mv node_modules bundled-node_modules
    ${lib.getExe jq} --argjson bundled '${builtins.toJSON bundled}' '
      del(.bundledDependencies, .devDependencies, .scripts)
      | .dependencies |= with_entries(select(.key as $k | $bundled | index($k) | not))
      | (if .resolutions then .overrides = .resolutions | del(.resolutions) else . end)
    ' package.json > package.json.new
    mv package.json.new package.json
    cp ${./package-lock.json} package-lock.json
  '';

  # The tarball already holds the compiled CLI.
  dontNpmBuild = true;

  # Compile both node-pty addons with node-gyp against this nodejs. Without
  # it the @homebridge fork loads the prebuilt pty.node it ships.
  env.npm_config_build_from_source = "true";

  # Upstream's postinstall unpacks ripgrep, difftastic and zellij from
  # multi-platform archives into tools/unpacked. Drop the archives and point
  # the CLI's lookup at the nixpkgs builds instead.
  #
  # The Agent SDK's optional native `claude` builds (450 MB, glibc and musl)
  # go too: Happier runs the Claude Code it finds on PATH or in
  # HAPPIER_CLAUDE_PATH, and accepts a wrapper script there.
  postInstall = ''
    lib=$out/lib/node_modules/@happier-dev/cli
    cp -r bundled-node_modules/. $lib/node_modules/
    rm -rf $lib/node_modules/@anthropic-ai/claude-agent-sdk-linux-*

    # Keep the compiled addons and node-pty's spawn-helper; the rest of the
    # node-gyp tree refers to the nodejs source, python3 and npm.
    for pty in node-pty @homebridge/node-pty-prebuilt-multiarch; do
      build=$lib/node_modules/$pty/build
      find $build -mindepth 1 -maxdepth 1 ! -name Release -exec rm -rf {} +
      rm -rf $build/Release/{obj.target,.deps}
    done

    rm -rf $lib/tools/archives
    mkdir -p $lib/tools/unpacked
    ln -s ${lib.getExe ripgrep} $lib/tools/unpacked/rg
    ln -s ${lib.getExe difftastic} $lib/tools/unpacked/difft
    ln -s ${lib.getExe zellij} $lib/tools/unpacked/zellij

    for bin in happier happier-mcp; do
      wrapProgram $out/bin/$bin \
        --prefix PATH : ${
          lib.makeBinPath [
            nodejs
            ripgrep
            difftastic
          ]
        }
    done
    # happier-dev selects upstream's development variant; keep the two
    # commands a packaged install supports.
    rm -f $out/bin/happier-dev
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "--version";
  versionCheckKeepEnvironment = [ "HOME" ];
  preInstallCheck = ''
    export HOME=$(mktemp -d)
  '';

  passthru = {
    category = "AI tools";
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Mobile, web and desktop control room for Claude Code, Codex and other coding agents";
    homepage = "https://happier.dev";
    changelog = "https://github.com/happier-dev/happier/releases/tag/cli-v${finalAttrs.version}";
    downloadPage = "https://www.npmjs.com/package/@happier-dev/cli";
    license = lib.licenses.mit;
    # sharp's libvips comes as a prebuilt shared library (@img/sharp-libvips-*).
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "happier";
    platforms = lib.platforms.linux;
  };
})
