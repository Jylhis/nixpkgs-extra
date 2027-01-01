# x8, a hidden HTTP parameter discovery tool. Not in nixpkgs.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
  versionCheckHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "x8";
  version = "4.3.0";

  src = fetchFromGitHub {
    owner = "Sh1Yo";
    repo = "x8";
    tag = "v${finalAttrs.version}";
    hash = "sha256-sQ3L2z0MTgpbYzg0qxeT5RRCSMVhxeXLVOfNL6h/AUw=";
  };

  # time 0.3.20 in the shipped lockfile no longer compiles with current
  # Rust (E0282 type inference). The patch is the result of
  # `cargo update -p time --precise 0.3.36`: besides time it moves the lock
  # to format 4 and updates what time pulls in (proc-macro2, quote, serde,
  # syn).
  cargoPatches = [ ./time-0.3.36.patch ];

  cargoHash = "sha256-UkG8vaT1xwASjmdNZB1vDCKuUXoHzB98tN3B3IxZ/JY=";

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  # These build a reqwest client, which reads /etc/resolv.conf (absent in
  # the sandbox).
  checkFlags = [
    "--skip=network::tests::tests::request_defaults_generation"
    "--skip=network::tests::tests::json_request_body_generation"
    "--skip=network::tests::tests::query_creation"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru = {
    category = "Security";
    upstream = [ "nixpkgs" ];
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Hidden HTTP parameter discovery suite";
    homepage = "https://github.com/Sh1Yo/x8";
    changelog = "https://github.com/Sh1Yo/x8/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "x8";
    platforms = lib.platforms.unix;
  };
})
