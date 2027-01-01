# `nix flake check` set:
#   pkgs-<name>              every package builds and has an FHS-like $out
#                            (not those with meta.hydraPlatforms = [ ])
#   pkgs-<name>-<test>       every derivation in a package's passthru.tests
#   nixos-<name>, home-<name> modules/<kind>/<name>/test.nix (eval tests)
#   vm-<name>                modules/nixos/<name>/vm-test.nix
#   override-<name>          every overrides/<name>.nix builds
#   llm-agents-override-<name> every llm-agents-overrides/<name>.nix builds
#   llm-agents-ocr-git-path  ocr wrapper puts the pinned git first on PATH
#   the rest                 repo-wide lints in this directory
{
  pkgs,
  repo,
  packages,
  repoWith,
  home-manager,
  llm-agents,
}:
let
  inherit (pkgs) lib;

  callCheck =
    file:
    import file {
      inherit
        pkgs
        repo
        repoWith
        home-manager
        llm-agents
        ;
    };

  testLib = import ./lib.nix { inherit pkgs home-manager; };

  # meta.hydraPlatforms = [ ] marks a package too slow to build in CI, as in
  # nixpkgs. The eval and nur-eval jobs still evaluate it.
  ciPackages = lib.filterAttrs (_: pkg: pkg.meta.hydraPlatforms or null != [ ]) packages;

  packageChecks = lib.mapAttrs' (
    name: pkg: lib.nameValuePair "pkgs-${name}" (import ./fhs-layout.nix { inherit pkgs; } name pkg)
  ) ciPackages;

  packageTests = lib.concatMapAttrs (
    name: pkg:
    lib.mapAttrs' (test: drv: lib.nameValuePair "pkgs-${name}-${test}" drv) (
      lib.filterAttrs (
        _: drv: lib.isDerivation drv && lib.meta.availableOn pkgs.stdenv.hostPlatform drv
      ) (pkg.passthru.tests or { })
    )
  ) ciPackages;

  moduleTests =
    kind: file: prefix:
    let
      dir = ../modules + "/${kind}";
      names = lib.optionals (builtins.pathExists dir) (
        lib.attrNames (
          lib.filterAttrs (
            name: type:
            type == "directory" && ((builtins.readDir (dir + "/${name}"))."default.nix" or null) == "regular"
          ) (builtins.readDir dir)
        )
      );
      withTest = lib.filter (name: builtins.pathExists (dir + "/${name}/${file}")) names;
    in
    # A test built with runCasesOn is dropped where its platforms exclude
    # this system, like packageTests above.
    lib.filterAttrs (_: drv: lib.meta.availableOn pkgs.stdenv.hostPlatform drv) (
      lib.listToAttrs (
        map (
          name:
          lib.nameValuePair "${prefix}-${name}" (
            import (dir + "/${name}/${file}") {
              inherit pkgs lib testLib;
              inherit (repo) nixosModules homeModules;
              extraPkgs = repo.packages;
              extraLib = repo.lib;
              module = repo."${kind}Modules".${name};
            }
          )
        ) withTest
      )
    );

  # Skipped while nixpkgs' own attribute fails to evaluate (marked broken, or
  # a broken dependency): that is upstream's to fix, not the override's.
  # Errors in the override itself still fail. An override that evaluates
  # where nixpkgs' attribute does not exists to fix that, so it is built.
  upstreamEvaluates = name: (builtins.tryEval (pkgs.${name}.drvPath or null)).success;
  fixesEvaluation = drv: (builtins.tryEval (drv.drvPath or null)).success;

  # An override that returns a package set (grafanaPlugins, haxePackages) is
  # not a derivation: check the members it adds or replaces instead, built as
  # override-<set>-<member>.
  overrideChecks =
    let
      buildable = lib.filterAttrs (
        name: drv:
        (upstreamEvaluates name || fixesEvaluation drv) && lib.meta.availableOn pkgs.stdenv.hostPlatform drv
      ) repo.overrides;

      changedMembers =
        name: set:
        lib.filterAttrs (
          member: drv:
          lib.isDerivation drv
          && lib.meta.availableOn pkgs.stdenv.hostPlatform drv
          && drv.drvPath != (pkgs.${name}.${member} or { drvPath = null; }).drvPath
        ) set;
    in
    lib.concatMapAttrs (
      name: value:
      if lib.isDerivation value then
        {
          "override-${name}" = value;
        }
        // lib.mapAttrs' (test: drv: lib.nameValuePair "override-${name}-${test}" drv) (
          lib.filterAttrs (
            test: drv:
            lib.isDerivation drv
            && lib.meta.availableOn pkgs.stdenv.hostPlatform drv
            && drv.drvPath != (pkgs.${name}.passthru.tests.${test} or { drvPath = null; }).drvPath
          ) (value.passthru.tests or { })
        )
      else
        lib.mapAttrs' (member: drv: lib.nameValuePair "override-${name}-${member}" drv) (
          changedMembers name value
        )
    ) buildable;

  # pkgs.llm-agents as a consumer sees it, before and after our overlay.
  llmAgentsPkgs = pkgs.extend llm-agents.overlays.shared-nixpkgs;
  llmAgentsOverridden = llmAgentsPkgs.extend repo.overlays.llm-agents;
  llmAgentsUpstreamEvaluates =
    name: (builtins.tryEval llmAgentsPkgs.llm-agents.${name}.drvPath).success;

  llmAgentsOverrideChecks = lib.listToAttrs (
    map (name: lib.nameValuePair "llm-agents-override-${name}" llmAgentsOverridden.llm-agents.${name}) (
      lib.filter (
        name:
        llmAgentsPkgs.llm-agents ? ${name}
        && llmAgentsUpstreamEvaluates name
        && lib.meta.availableOn pkgs.stdenv.hostPlatform llmAgentsOverridden.llm-agents.${name}
      ) (import ../llm-agents-overrides { inherit lib; }).names
    )
  );

  vmTests = moduleTests "nixos" "vm-test.nix" "vm";
in
packageChecks
// packageTests
// overrideChecks
// llmAgentsOverrideChecks
// moduleTests "nixos" "test.nix" "nixos"
// moduleTests "home" "test.nix" "home"
// vmTests
// {
  meta-completeness = callCheck ./meta-completeness.nix;
  meta-style = callCheck ./meta-style.nix;
  check-meta = callCheck ./check-meta.nix;
  maintainers = callCheck ./maintainers.nix;
  module-options = callCheck ./module-options.nix;
  module-exports = callCheck ./module-exports.nix;
  parse = callCheck ./parse.nix;
  upstream-targets = callCheck ./upstream-targets.nix;
  # Builds lint-commits, running its Go tests.
  lint-commits = import ../scripts/lint-commits/package.nix { inherit pkgs repo; };
  # Builds the update app, running shellcheck on it.
  update = import ../scripts/update.nix { inherit pkgs packages; };
  no-nixpkgs-clash = callCheck ./no-nixpkgs-clash.nix;
  overrides-target-exists = callCheck ./overrides-target-exists.nix;
  llm-agents-target-exists = callCheck ./llm-agents-target-exists.nix;
  llm-agents-ocr-git-path = callCheck ./llm-agents-ocr-git-path.nix;
  overlay = callCheck ./overlay.nix;
  ast-grep = callCheck ./ast-grep.nix;
  format = callCheck ./format.nix;
  docs-current = callCheck ./docs-current.nix;
}
