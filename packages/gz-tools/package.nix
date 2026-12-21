# Gazebo's `gz` command-line front end (Jetty, gz-tools 2), which dispatches
# to the subcommands other Gazebo libraries install.
# nixpkgs ships gz-tools 2.0.4 too, without the CMAKE_INSTALL_*DIR and
# USE_SYSTEM_BACKWARDCPP flags or the GZ_CONFIG_PATH setup hook, so this one is
# internal (packages/default.nix): gz-transport, gz-fuel-tools and sdformat
# build against it, and it is not exported. Once nixpkgs takes these fixes,
# drop this directory and let them use pkgs.gz-tools.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  gz-cmake,
  backward-cpp,
  ruby,
  ctestCheckHook,
  versionCheckHook,
  nix-update-script,
  replaceVarsWith,
  testers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "gz-tools";
  version = "2.0.4";

  src = fetchFromGitHub {
    owner = "gazebosim";
    repo = "gz-tools";
    tag = "gz-tools${lib.versions.major finalAttrs.version}_${finalAttrs.version}";
    hash = "sha256-WVeZg7Wreqz0eScbrgELEAsmpfr1Dy7HogZFjGEht/I=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  nativeBuildInputs = [ cmake ];
  # bin/gz is a Ruby script: ruby in buildInputs patches its shebang.
  buildInputs = [
    gz-cmake
    backward-cpp
    ruby
  ];

  # Upstream builds runtime paths as `../../../${CMAKE_INSTALL_LIBEXECDIR}`
  # (from lib/ruby/gz) or `${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR}`,
  # which double up with the absolute dirs the cmake hook passes. This is a
  # single-output package, so relative dirs install to the same place.
  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_INSTALL_BINDIR" "bin")
    (lib.cmakeFeature "CMAKE_INSTALL_LIBDIR" "lib")
    (lib.cmakeFeature "CMAKE_INSTALL_LIBEXECDIR" "libexec")
    (lib.cmakeBool "USE_SYSTEM_BACKWARDCPP" true)
  ];

  setupHook = ./setup-hook.sh;

  env = {
    # `gz` globs `$GZ_CONFIG_PATH/*.yaml`, so this has to be a directory.
    GZ_CONFIG_PATH = replaceVarsWith {
      name = "test.yaml";
      dir = ".";
      src = ./test.yml;
      replacements = {
        inherit (finalAttrs) version;
      };
    };
  };

  doCheck = true;
  nativeCheckInputs = [
    ruby
    ctestCheckHook
  ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "--help";
  versionCheckKeepEnvironment = "GZ_CONFIG_PATH";

  passthru = {
    category = "Robotics";
    updateScript = nix-update-script {
      extraArgs = [
        "--version-regex"
        "gz-tools${lib.versions.major finalAttrs.version}_([0-9.]+)$"
      ];
    };
    tests.smoke = testers.runCommand {
      name = "gz-tools-smoke-test";
      nativeBuildInputs = [ finalAttrs.finalPackage ];
      inherit (finalAttrs) env;
      script = ''
        gz --commands | grep -F "testcmd"
        gz help | grep -F "testcmd"
        gz help | grep -F "Use 'gz help <command>'"
        touch $out
      '';
    };
  };

  meta = {
    description = "Command-line front end for Gazebo libraries";
    homepage = "https://github.com/gazebosim/gz-tools";
    downloadPage = "https://github.com/gazebosim/gz-tools";
    changelog = "https://github.com/gazebosim/gz-tools/blob/${finalAttrs.src.tag}/Changelog.md";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "gz";
    platforms = lib.platforms.linux;
  };
})
