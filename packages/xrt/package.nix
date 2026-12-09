# Adapted from noamsto/nix-amd-ai (MIT), rev 5b82496, pkgs/xrt.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  git,
  python312,
  boost188,
  opencl-headers,
  opencl-clhpp,
  ocl-icd,
  rapidjson,
  protobuf,
  elfutils,
  libdrm,
  systemdLibs,
  curl,
  openssl,
  libuuid,
  libxcrypt,
  ncurses,
  libsystemtap,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "xrt";
  # Pinned to the commit that amd/xdna-driver branch 1.7 references as a submodule
  # (see xrt-plugin-amdxdna); bump the two together, so no updateScript.
  version = "0-unstable-2026-06-04";

  src = fetchFromGitHub {
    owner = "Xilinx";
    repo = "XRT";
    rev = "8661761775a266b11992a3bd6eb08209d88aa845";
    hash = "sha256-JrqJIGJoQiXTwXjZpqAXVaHx+6i09B1qtqkJzoRPZKw=";
    fetchSubmodules = true;
  };

  # Python with packages needed by spec_tool.py during build
  pythonWithPackages = python312.withPackages (ps: [
    ps.pyyaml
    ps.markdown
    ps.jinja2
    ps.pybind11
  ]);

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    git
    finalAttrs.pythonWithPackages
  ];

  buildInputs = [
    boost188
    opencl-headers
    opencl-clhpp
    ocl-icd
    rapidjson
    protobuf
    elfutils
    libdrm
    systemdLibs
    curl
    openssl
    libuuid
    libxcrypt
    ncurses
    libsystemtap
  ];

  strictDeps = true;

  cmakeDir = "../src";

  cmakeFlags = [
    "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}/opt/xilinx/xrt"
    "-DXRT_INSTALL_PREFIX=${placeholder "out"}/opt/xilinx/xrt"
    "-DCMAKE_BUILD_TYPE=Release"
    # Disable kernel module building (we use mainline amdxdna)
    "-DXRT_DKMS_DRIVER_SRC_BASE_DIR="
    # abseil-cpp >= 20260817 sets ABSL_OPTION_USE_STD_ORDERING=1, which needs
    # C++20 in every consumer, but XRT defaults to C++17 (settings.cmake,
    # guarded by `if (NOT CMAKE_CXX_STANDARD)`), so override it.
    "-DCMAKE_CXX_STANDARD=20"
    # XRT_UPSTREAM_DEBIAN enables XRT_UPSTREAM which propagates to AIEBU_UPSTREAM
    # This disables static linking in aiebu tools
    "-DXRT_UPSTREAM_DEBIAN=ON"
    # Override install dirs to relative paths to prevent aiebu cmake path issues
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    # Enable Python bindings (pyxrt)
    "-DXRT_ENABLE_PYXRT=ON"
    "-DPython3_EXECUTABLE=${finalAttrs.pythonWithPackages}/bin/python3"
    "-DPython3_INCLUDE_DIR=${finalAttrs.pythonWithPackages}/include/python3.12"
    "-DPython3_LIBRARY=${finalAttrs.pythonWithPackages}/lib/libpython3.12.so"
    "-DPYTHON_EXECUTABLE=${finalAttrs.pythonWithPackages}/bin/python3"
  ];

  postPatch = ''
    substituteInPlace src/python/pybind11/CMakeLists.txt \
      --replace-fail '/usr/bin/python3' "${finalAttrs.pythonWithPackages}/bin/python3"

    # Absolute install destinations would write outside $out.
    substituteInPlace \
      src/CMake/version.cmake \
      src/CMake/dkms.cmake \
      src/CMake/dkms-aws.cmake \
      --replace-fail '/usr/src/xrt-' "\''${CMAKE_INSTALL_PREFIX}/share/xrt-dkms-src/xrt-"
    substituteInPlace \
      src/runtime_src/core/tools/xbflash2/CMakeLists.txt \
      src/runtime_src/core/pcie/tools/xbflash.qspi/CMakeLists.txt \
      --replace-fail '"/usr/local/bin"' "\"\''${CMAKE_INSTALL_PREFIX}/bin\""
    substituteInPlace src/CMake/icd.cmake \
      --replace-fail '/etc/OpenCL/vendors' "\''${CMAKE_INSTALL_PREFIX}/etc/OpenCL/vendors"

    # nativeLnx.cmake reads the distribution from /etc/os-release, which the
    # sandbox lacks.
    mkdir -p $TMPDIR/etc
    printf 'ID=nixos\nVERSION_ID="25.11"\n' > $TMPDIR/etc/os-release
    substituteInPlace src/CMake/nativeLnx.cmake \
      --replace-fail '/etc/os-release' "$TMPDIR/etc/os-release"

    substituteInPlace src/runtime_src/core/common/aiebu/cmake/linux.cmake \
      --replace-fail ' -Werror' ""

    # The spec-tool-deps target downloads markdown_graphviz_svg.py at install
    # time: provide a stub and turn the download into a no-op.
    cat > src/runtime_src/core/common/aiebu/specification/markdown_graphviz_svg.py << 'EOF'
    # Stub for https://github.com/Tanami/markdown-graphviz-svg
    from markdown.extensions import Extension

    class GraphvizBlocksExtension(Extension):
        def extendMarkdown(self, md):
            pass

    GraphvizExtension = GraphvizBlocksExtension

    def makeExtension(**kwargs):
        return GraphvizBlocksExtension(**kwargs)
    EOF
    substituteInPlace \
      src/runtime_src/core/common/aiebu/specification/CMakeLists.txt \
      src/runtime_src/core/common/aiebu/src/python/CMakeLists.txt \
      --replace-fail 'COMMAND wget' 'COMMAND true # wget'

    # spec_tool.py regenerates the checked-in isa.h with the stubbed markdown
    # module and breaks the aiebu build, so skip the generation targets.
    cat > src/runtime_src/core/common/aiebu/specification/aie2ps/CMakeLists.txt << 'EOF'
    message(STATUS "Skipping aie2ps spec generation (Nix build)")
    EOF

    patchShebangs --build src/runtime_src/core/common/aiebu/specification/
    patchShebangs --build src/runtime_src/core/common/aiebu/src/python/
  '';

  postInstall = ''
    # Create convenience symlinks at top level
    mkdir -p $out/bin $out/lib $out/include

    for bin in $out/opt/xilinx/xrt/bin/*; do
      ln -sf $bin $out/bin/
    done

    for lib in $out/opt/xilinx/xrt/lib/*.so*; do
      ln -sf $lib $out/lib/
    done

    # Only bin/lib/include/... may sit directly under $out
    mkdir -p $out/share/xrt
    cp $out/opt/xilinx/xrt/setup.sh $out/share/xrt/

    # Create pkg-config file
    mkdir -p $out/lib/pkgconfig
    cat > $out/lib/pkgconfig/xrt.pc << EOF
    prefix=$out/opt/xilinx/xrt
    exec_prefix=\''${prefix}
    libdir=\''${exec_prefix}/lib
    includedir=\''${prefix}/include

    Name: XRT
    Description: Xilinx Runtime for AMD NPU
    Version: ${finalAttrs.version}
    Libs: -L\''${libdir} -lxrt_coreutil
    Cflags: -I\''${includedir}
    EOF
  '';

  passthru = {
    category = "AMD NPU";
    library = true;
  };

  meta = {
    description = "Xilinx Runtime (XRT) for AMD Ryzen AI NPU";
    homepage = "https://github.com/Xilinx/XRT";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    platforms = [ "x86_64-linux" ];
    # Slow to build: CI evaluates it but does not build it.
    hydraPlatforms = [ ];
  };
})
