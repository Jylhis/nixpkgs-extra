# FastFlowLM: NPU-optimized LLM runtime (XDNA-2 only, Strix Point / Strix
# Halo).
# Adapted from noamsto/nix-amd-ai (MIT), rev 5b82496, pkgs/fastflowlm.
{
  lib,
  stdenv,
  fetchFromGitHub,
  oniguruma,
  cmake,
  ninja,
  pkg-config,
  boost,
  curl,
  fftw,
  fftwFloat,
  fftwLongDouble,
  ffmpeg,
  readline,
  libedit,
  libuuid,
  libdrm,
  libjpeg_turbo,
  libwebp,
  libopus,
  libogg,
  libvorbis,
  cargo,
  rustc,
  rustPlatform,
  autoPatchelfHook,
  xrt,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "fastflowlm";
  version = "1.0.13";

  src = fetchFromGitHub {
    owner = "FastFlowLM";
    repo = "FastFlowLM";
    tag = "v${finalAttrs.version}";
    hash = "sha256-4HFqZrHGo1Kpeyku6LRqWrDnrCb31fbhmBDVGRkdxDg=";
    fetchSubmodules = true;
  };

  cargoDeps = rustPlatform.importCargoLock {
    lockFile = ./Cargo.lock;
  };

  cargoRoot = "third_party/tokenizers-cpp/rust";

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    cargo
    rustc
    rustPlatform.cargoSetupHook
    autoPatchelfHook
  ];

  buildInputs = [
    boost
    curl
    fftw
    fftwFloat
    fftwLongDouble
    ffmpeg
    readline
    libedit
    oniguruma
    libuuid
    libdrm
    libjpeg_turbo
    libwebp
    libopus
    libogg
    libvorbis
    stdenv.cc.cc.lib
    xrt
  ];

  postPatch = ''
    # Cargo.lock is not committed upstream; inject our copy
    cp ${./Cargo.lock} third_party/tokenizers-cpp/rust/Cargo.lock

    # Upstream builds static codecs with ExternalProject and has no
    # system-library switch; these define the same targets from pkg-config.
    cp ${./image-codecs.cmake} src/cmake/FlmImageCodecs.cmake
    cp ${./audio-codecs.cmake} src/cmake/FlmAudioCodecs.cmake
  '';

  dontUseCmakeConfigure = true;

  configurePhase = ''
    runHook preConfigure
    cmake -S src -B src/build \
      -GNinja \
      -DCMAKE_BUILD_TYPE=Release \
      -DFLM_VERSION="${finalAttrs.version}" \
      -DNPU_VERSION="32.0.203.304" \
      "-DXRT_INCLUDE_DIR=${xrt}/opt/xilinx/xrt/include" \
      "-DXRT_LIB_DIR=${xrt}/opt/xilinx/xrt/lib" \
      -DCMAKE_EXE_LINKER_FLAGS=-lonig \
      -DCMAKE_INSTALL_PREFIX=$out \
      -DCMAKE_XCLBIN_PREFIX=$out/share/flm
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    ninja -C src/build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    ninja -C src/build install
    runHook postInstall
  '';

  passthru = {
    category = "AMD NPU";
    # Cargo.lock is not committed upstream: regenerate it by hand on a bump.
    updateScript = nix-update-script { };
  };

  meta = {
    description = "NPU-optimized LLM runtime for AMD Ryzen AI";
    homepage = "https://github.com/FastFlowLM/FastFlowLM";
    changelog = "https://github.com/FastFlowLM/FastFlowLM/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = [ "x86_64-linux" ];
    # Builds xrt (slow): CI evaluates it but does not build it.
    hydraPlatforms = [ ];
    mainProgram = "flm";
  };
})
