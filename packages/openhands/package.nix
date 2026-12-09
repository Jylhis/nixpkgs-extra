{
  lib,
  buildNpmPackage,
  fetchgit,
  jq,
  nodejs,
  makeWrapper,
  git,
  tmux,
  ripgrep,
  versionCheckHook,
  nix-update-script,
  openhands-python,
}:

buildNpmPackage (finalAttrs: {
  pname = "openhands";
  version = "1.51.0";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchgit {
    url = "https://github.com/OpenHands/OpenHands.git";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vP4CVz8B9eX857DIf+yfcAzQqG+UndWQNiLoQLikS0A=";
  };

  npmDepsFetcherVersion = 2;
  # Refresh with `lib.fakeHash` if the pin or lockfile changes.
  npmDepsHash = "sha256-c2PRRiuCgRcni+ZCIsy9h73229k9VBy22MOzcfRUXP8=";

  # husky (prepare hook) and the electron binary download, neither of which
  # the web build needs.
  npmFlags = [ "--ignore-scripts" ];
  env.ELECTRON_SKIP_BINARY_DOWNLOAD = "1";

  nativeBuildInputs = [ makeWrapper ];

  # prefetch-npm-deps rejects missing integrity fields.
  postPatch = ''
    ${lib.getExe jq} '.packages["node_modules/@babel/runtime"].integrity =
          "sha512-Nq8OhGWiZIZGV6hLHoyAKLLcJihP/xFeBMGJoUrxTX2psI8dCifzLhZISFb+VWS3wFMRDmCGw5R+dOySCqPLhw=="' \
      package-lock.json > package-lock.json.tmp
    mv package-lock.json.tmp package-lock.json

    # vite bakes this absolute path into the bundle. Point it at $out, not
    # the build sandbox.
    substituteInPlace vite.config.ts \
      --replace-fail 'dirname(_require.resolve("@openhands/extensions/package.json"))' \
        '"${placeholder "out"}/lib/node_modules/@openhands/agent-canvas/node_modules/@openhands/extensions"'
  '';

  # Rewrite the `uvx` command builders and the launcher's uvx check to run the
  # Nix-built binaries. Not in postPatch, so fetching npm deps needs no Python.
  postConfigure = ''
    substituteInPlace scripts/dev-safe.mjs \
      --replace-fail 'command: "uvx",' 'command: "${openhands-python}/bin/agent-server",' \
      --replace-fail 'args: uvxArgs,' 'args: [],'

    substituteInPlace scripts/dev-with-automation.mjs \
      --replace-fail 'command: "uvx",' 'command: "${openhands-python}/bin/uvicorn",' \
      --replace-fail 'args: uvxArgs,' 'args: ["openhands.automation.app:app"],' \
      --replace-fail 'checkUvx: !args.frontendOnly,' 'checkUvx: false,'
  '';

  # `build` == `build:app` == `make-i18n && react-router build` (-> build/).
  npmBuildScript = "build";

  # libtmux (terminal tool) shells out to tmux.
  postInstall = ''
    find $out/lib/node_modules -name '*.map' -delete

    wrapProgram $out/bin/agent-canvas \
      --prefix PATH : ${
        lib.makeBinPath [
          nodejs
          git
          tmux
          ripgrep
          openhands-python
        ]
      }
    ln -s agent-canvas $out/bin/openhands
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru = {
    category = "AI tools";
    updateScript = nix-update-script { };
  };

  meta = {
    description = "AI software engineering agent with the Agent Canvas web interface";
    homepage = "https://github.com/OpenHands/OpenHands";
    changelog = "https://github.com/OpenHands/OpenHands/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = lib.platforms.linux;
    mainProgram = "openhands";
  };
})
