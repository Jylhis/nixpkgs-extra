# Adapted from noamsto/nix-amd-ai (MIT), rev 37f15b8, pkgs/xrt-plugin-amdxdna.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  git,
  python3,
  boost188,
  rapidjson,
  libdrm,
  elfutils,
  libuuid,
  libsystemtap,
  xrt,
}:
# Lockstep with the xrt package: bump both together.
stdenv.mkDerivation (finalAttrs: {
  pname = "xrt-plugin-amdxdna";
  version = "1.7-unstable-2026-07-22";
  pluginVersion = "2.21.0";

  src = fetchFromGitHub {
    owner = "amd";
    repo = "xdna-driver";
    rev = "4e5aed38f3b74a5a9a2c7a6222eaff1a8be54305";
    hash = "sha256-YUiM9u9vtISttbThTt9fTtBB/w3d5UatGyVK5mAgWNM=";
    fetchSubmodules = true;
  };

  # Builds the shim against the installed XRT (find_package) instead of the
  # XRT source tree.
  patches = [ ./use-system-xrt.patch ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    git
    python3
  ];

  buildInputs = [
    boost188
    rapidjson
    libdrm
    elfutils
    libuuid
    libsystemtap
    xrt
  ];

  strictDeps = true;

  cmakeFlags = [
    "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}/opt/xilinx/xrt"
    "-DCMAKE_BUILD_TYPE=Release"
    # The cmake hook sets absolute install dirs, which ignore the prefix.
    "-DCMAKE_INSTALL_LIBDIR=lib"
    # The kernel driver comes from the mainline amdxdna module.
    "-DSKIP_KMOD=ON"
    "-DXRT_UPSTREAM=ON"
    # Internal headers the shim needs but the installed XRT does not ship.
    "-DXRT_SOURCE_DIR=${xrt.src}/src"
    # xrt-config.cmake sits under XRT's non-standard prefix.
    "-DCMAKE_PREFIX_PATH=${xrt}/opt/xilinx/xrt"
  ];

  postInstall = ''
    mkdir -p $out/lib
    for lib in $out/opt/xilinx/xrt/lib/*.so*; do
      ln -sf $lib $out/lib/
    done

    # Create pkg-config file
    mkdir -p $out/lib/pkgconfig
    cat > $out/lib/pkgconfig/xrt-amdxdna.pc << EOF
    prefix=$out/opt/xilinx/xrt
    exec_prefix=\''${prefix}
    libdir=\''${exec_prefix}/lib
    includedir=\''${prefix}/include

    Name: XRT-AMDXDNA
    Description: AMD XDNA Plugin for Xilinx Runtime
    Version: ${finalAttrs.pluginVersion}
    Requires: xrt
    Libs: -L\''${libdir} -lxrt_driver_xdna
    EOF
  '';

  passthru = {
    category = "AMD NPU";
    library = true;
  };

  meta = {
    description = "AMD XDNA driver plugin for XRT, adding Ryzen AI NPU support";
    homepage = "https://github.com/amd/xdna-driver";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = [ "x86_64-linux" ];
    # Builds xrt (slow): CI evaluates it but does not build it.
    hydraPlatforms = [ ];
  };
})
