# nixpkgs-extra

Nix packages and NixOS / Home Manager modules that are not in nixpkgs.
x86_64-linux and aarch64-linux; CI covers x86_64-linux only.

## Use

With flakes:

```nix
{
  inputs.nixpkgs-extra.url = "github:Jylhis/nixpkgs-extra";

  outputs = { nixpkgs, nixpkgs-extra, ... }: {
    nixosConfigurations.example = nixpkgs.lib.nixosSystem {
      modules = [
        # every package at the top level of pkgs
        { nixpkgs.overlays = [ nixpkgs-extra.overlays.default ]; }
        nixpkgs-extra.nixosModules.opensnitch-baseline
        { services.opensnitchBaseline.enable = true; }
      ];
    };
  };
}
```

Run a package directly: `nix run github:Jylhis/nixpkgs-extra#<name>`.

Without flakes, `default.nix` takes your nixpkgs:

```nix
let
  extra = import (fetchTarball "https://github.com/Jylhis/nixpkgs-extra/archive/main.tar.gz") {
    inherit pkgs;
  };
in
extra.packages.<name> # also extra.overlays.default, extra.nixosModules, extra.homeModules
```

Modules don't need the overlay: their `package` options default to this
repo's builds. The overlay only adds the packages to `pkgs`.

### NUR

Through the [NUR](https://github.com/nix-community/NUR), from `nur.nix`:

- packages: `nur.repos.jylhis.<name>`
- modules: `nur.repos.jylhis.modules.nixos.<name>` and
  `nur.repos.jylhis.modules.homeManager.<name>`
- the overlay: `nur.repos.jylhis.overlays.default`

To test a checkout through NUR's `repoOverrides`, import `nur.nix`, not the
repository root: `jylhis = import ./nixpkgs-extra/nur.nix { inherit pkgs; };`.
The root `default.nix` keeps the packages under `packages`.

### Binary cache

CI pushes builds to the `jylhis-extra` Cachix cache and reads
`nix.j10s.io/jylhis`, the public build-cache-store cache of the Jylhis
projects, first:

```nix
nix.settings = {
  extra-substituters = [
    "https://nix.j10s.io/jylhis"
    "https://jylhis-extra.cachix.org"
  ];
  extra-trusted-public-keys = [
    "nix.j10s.io-jylhis-1:3WEtBoXI0ZeR93xQ28UsWR26kz1yjihMNlwBLAn3GjI="
    "jylhis-extra.cachix.org-1:fG6wVx1e7AaS7vodJoR+0Lk2nhISY3NzGDMAZ2veXKk="
  ];
};
```

A build only hits the cache when your nixpkgs is a revision CI built
against: the one in `flake.lock`, or for NUR a nixos-unstable that a daily
job has built. Unfree packages are not cached.

Option references: [NixOS modules](docs/nixos-options.md),
[Home Manager modules](docs/home-options.md).

## Packages

<!-- BEGIN PACKAGES -->
### AI tools

- [`ds4`](packages/ds4/package.nix): Native DeepSeek V4 inference engine with a Strix Halo ROCm backend ([homepage](https://github.com/antirez/ds4))
- [`happier`](packages/happier/package.nix): Mobile, web and desktop control room for Claude Code, Codex and other coding agents ([homepage](https://happier.dev))
- [`mem0-server`](packages/mem0-server/package.nix): Self-hosted mem0 REST API server ([homepage](https://github.com/mem0ai/mem0/tree/main/server))
- [`mem0ai`](packages/mem0ai/package.nix): Long-term memory layer for AI agents ([homepage](https://github.com/mem0ai/mem0))
- [`openhands`](packages/openhands/package.nix): AI software engineering agent with the Agent Canvas web interface ([homepage](https://github.com/OpenHands/OpenHands))
- [`openviking-server`](packages/openviking-server/package.nix): Server for OpenViking, a context filesystem for AI agents ([homepage](https://openviking.ai))
- [`playwright-cli`](packages/playwright-cli/package.nix): Playwright command-line interface for browser automation by coding agents ([homepage](https://github.com/microsoft/playwright-cli))

### AMD NPU

- [`fastflowlm`](packages/fastflowlm/package.nix): NPU-optimized LLM runtime for AMD Ryzen AI ([homepage](https://github.com/FastFlowLM/FastFlowLM))
- [`lemonade-server`](packages/lemonade-server/package.nix): Local AI server with OpenAI-compatible API for NPU/GPU inference ([homepage](https://github.com/lemonade-sdk/lemonade))
- [`mlir-aie`](packages/mlir-aie/package.nix): MLIR-based toolchain for the AMD AI Engine ([homepage](https://github.com/Xilinx/mlir-aie))
- [`onnxruntime-vitisai`](packages/onnxruntime-vitisai/package.nix): ONNX Runtime with the VitisAI execution provider for the AMD Ryzen AI NPU ([homepage](https://github.com/microsoft/onnxruntime))
- [`python-onnxruntime-vitisai`](packages/python-onnxruntime-vitisai/package.nix): ONNX Runtime Python bindings with the VitisAI execution provider ([homepage](https://github.com/microsoft/onnxruntime))
- [`trace-logging`](packages/trace-logging/package.nix): Trace logging library for AMD Vitis AI ([homepage](https://github.com/amd/trace_logging))
- [`vllm-rocm`](packages/vllm-rocm/package.nix): Prebuilt vLLM with the TheRock ROCm backend for AMD Strix APUs ([homepage](https://github.com/lemonade-sdk/vllm-rocm))
- [`xaiengine`](packages/xaiengine/package.nix): AMD AI Engine runtime driver library ([homepage](https://github.com/Xilinx/aie-rt))
- [`xrt`](packages/xrt/package.nix): Xilinx Runtime (XRT) for AMD Ryzen AI NPU ([homepage](https://github.com/Xilinx/XRT))
- [`xrt-plugin-amdxdna`](packages/xrt-plugin-amdxdna/package.nix): AMD XDNA driver plugin for XRT, adding Ryzen AI NPU support ([homepage](https://github.com/amd/xdna-driver))

### Desktop applications

- [`mermaid-live-editor`](packages/mermaid-live-editor/package.nix): Live editor for Mermaid diagrams ([homepage](https://github.com/mermaid-js/mermaid-live-editor))
- [`vibe-desktop`](packages/vibe-desktop/package.nix): Desktop client for Mistral AI Vibe ([homepage](https://docs.mistral.ai/vibe/code/desktop/linux))

### Developer tools

- [`ccache-storage-http-cpp`](packages/ccache-storage-http-cpp/package.nix): Remote storage helper for ccache using HTTP/HTTPS servers ([homepage](https://github.com/ccache/ccache-storage-http-cpp))
- [`ellsp`](packages/ellsp/package.nix): Language Server Protocol server for Emacs Lisp ([homepage](https://github.com/elisp-lsp/Ellsp))
- [`haxe-lime`](packages/haxe-lime/package.nix): Foundational Haxe framework for cross-platform native and web development ([homepage](https://lime.openfl.org/))
- [`hxp`](packages/hxp/package.nix): Cross-platform build tools for desktop, mobile, web and consoles ([homepage](https://github.com/openfl/hxp))
- [`nix-ccache`](packages/nix-ccache/package.nix): Wrapper around ccache with a fixed cache directory for sandboxed Nix builds ([homepage](https://github.com/Jylhis/nixpkgs-extra/tree/main/packages/nix-ccache))
- [`nvidia-cli`](packages/nvidia-cli/package.nix): NVIDIA NGC command-line interface ([homepage](https://org.ngc.nvidia.com/setup/installers/cli))
- [`robotcode`](packages/robotcode/package.nix): Language server, debugger and CLI for Robot Framework ([homepage](https://robotcode.io))
- [`robotframework-robocop`](packages/robotframework-robocop/package.nix): Linter and formatter for Robot Framework ([homepage](https://github.com/MarketSquare/robotframework-robocop))
- [`workerd`](packages/workerd/package.nix): Cloudflare Workers JavaScript/Wasm runtime ([homepage](https://github.com/cloudflare/workerd))

### Libraries

- [`adblockparser`](packages/adblockparser/package.nix): Parser and matcher for Adblock Plus filter rules ([homepage](https://github.com/scrapinghub/adblockparser))
- [`pythainlp`](packages/pythainlp/package.nix): Thai natural language processing library ([homepage](https://pythainlp.org))

### Media

- [`hyperframes`](packages/hyperframes/package.nix): Write videos as HTML and render them to MP4 ([homepage](https://hyperframes.heygen.com))
- [`lazylibrarian`](packages/lazylibrarian/package.nix): Follows authors and downloads their ebooks, audiobooks and magazines ([homepage](https://lazylibrarian.gitlab.io/))

### Memory & Code Intelligence

- [`openviking`](packages/openviking/package.nix): Command-line client for OpenViking, a context filesystem for AI agents ([homepage](https://openviking.ai))

### Networking

- [`oryx`](packages/oryx/package.nix): TUI for sniffing network traffic using eBPF ([homepage](https://github.com/pythops/oryx))

### Observability

- [`arize-phoenix`](packages/arize-phoenix/package.nix): Self-hosted LLM tracing, evaluation and prompt management from Arize ([homepage](https://github.com/Arize-ai/phoenix))
- [`arize-phoenix-client`](packages/arize-phoenix-client/package.nix): Client for the Arize Phoenix LLM observability API ([homepage](https://github.com/Arize-ai/phoenix/tree/main/packages/phoenix-client))
- [`arize-phoenix-evals`](packages/arize-phoenix-evals/package.nix): LLM evaluation tools from Arize Phoenix ([homepage](https://github.com/Arize-ai/phoenix/tree/main/packages/phoenix-evals))
- [`arize-phoenix-otel`](packages/arize-phoenix-otel/package.nix): OpenTelemetry wrappers for sending traces to Arize Phoenix ([homepage](https://github.com/Arize-ai/phoenix/tree/main/packages/phoenix-otel))
- [`langfuse`](packages/langfuse/package.nix): Open source LLM engineering platform: observability, evals, prompt management ([homepage](https://langfuse.com))

### Reverse engineering

- [`ghidra-mcp`](packages/ghidra-mcp/package.nix): MCP server exposing Ghidra reverse-engineering to LLM clients via the GhidraMCP plugin ([homepage](https://github.com/LaurieWired/GhidraMCP))

### Robotics

- [`gz-common`](packages/gz-common/package.nix): Common libraries for Gazebo robot simulation ([homepage](https://github.com/gazebosim/gz-common))
- [`gz-fuel-tools`](packages/gz-fuel-tools/package.nix): Client library and command-line tools for Gazebo Fuel servers ([homepage](https://github.com/gazebosim/gz-fuel-tools))
- [`gz-msgs`](packages/gz-msgs/package.nix): Protobuf messages for Gazebo robot simulation ([homepage](https://github.com/gazebosim/gz-msgs))
- [`gz-plugin`](packages/gz-plugin/package.nix): Cross-platform C++ library for dynamically loading Gazebo plugins ([homepage](https://github.com/gazebosim/gz-plugin))
- [`gz-transport`](packages/gz-transport/package.nix): Transport library for Gazebo component communication ([homepage](https://github.com/gazebosim/gz-transport))
- [`sdformat`](packages/sdformat/package.nix): Simulation Description Format (SDFormat) parser and description files ([homepage](https://github.com/gazebosim/sdformat))

### Security

- [`autorecon`](packages/autorecon/package.nix): Multi-threaded network reconnaissance tool that automates service enumeration ([homepage](https://github.com/Tib3rius/AutoRecon))
- [`docker-bench-security`](packages/docker-bench-security/package.nix): Checks for common best practices around deploying Docker containers in production ([homepage](https://github.com/docker/docker-bench-security))
- [`dotdotpwn`](packages/dotdotpwn/package.nix): Directory traversal fuzzer for HTTP and FTP servers ([homepage](https://github.com/wireghoul/dotdotpwn))
- [`galeodes`](packages/galeodes/package.nix): Selenium helper that opens pages in a browser and captures them ([homepage](https://github.com/qeeqbox/galeodes))
- [`paramspider`](packages/paramspider/package.nix): Mine URL parameters from web archives ([homepage](https://github.com/devanshbatham/ParamSpider))
- [`social-analyzer`](packages/social-analyzer/package.nix): Find a person's profile across social media websites by username ([homepage](https://github.com/qeeqbox/social-analyzer))
- [`spiderfoot`](packages/spiderfoot/package.nix): OSINT automation tool that collects intelligence about a target ([homepage](https://github.com/smicallef/spiderfoot))
- [`x8`](packages/x8/package.nix): Hidden HTTP parameter discovery suite ([homepage](https://github.com/Sh1Yo/x8))
<!-- END PACKAGES -->

## Overrides

`overlays.overrides` replaces these nixpkgs attributes in place. It is
separate from `overlays.default` and opt-in: everything in your system that
depends on an overridden attribute rebuilds (libsolv and librepo feed dnf5,
micromamba and others), and the binary cache no longer covers it.

```nix
{ nixpkgs.overlays = [ nixpkgs-extra.overlays.overrides ]; }
```

With it, `ladybugdb` takes extensions at build time instead of downloading
them with `INSTALL`:

```nix
pkgs.ladybugdb.withExtensions (e: [ e.fts e.json ])
```

The `llm-agents.*` entries replace packages of
[numtide/llm-agents.nix](https://github.com/numtide/llm-agents.nix) inside
`pkgs.llm-agents`. Apply `overlays.llm-agents` after llm-agents'
`overlays.shared-nixpkgs`; without that set it does nothing.

```nix
{
  nixpkgs.overlays = [
    llm-agents.overlays.shared-nixpkgs
    nixpkgs-extra.overlays.llm-agents
  ];
}
```

<!-- BEGIN OVERRIDES -->
- [`aider-chat`](overrides/aider-chat.nix): aider-chat with bash and zsh completions, generated by `aider --shell-completions`.
- [`cf-vault`](overrides/cf-vault.nix): cf-vault 0.0.22 (nixpkgs has 0.0.18); later tags need Go 1.27.
- [`checkov`](overrides/checkov.nix): checkov with ecdsa's insecure mark waived inside its closure, so it evaluates again.
- [`grafanaPlugins`](overrides/grafanaPlugins.nix): grafanaPlugins with marcusolsson-treemap-panel, missing next to its marcusolsson siblings.
- [`haxePackages`](overrides/haxePackages.nix): haxePackages with hxcpp 4.3.171 (nixpkgs has 4.1.15, too old for lime 8.x).
- [`ladybugdb`](overrides/ladybugdb.nix): ladybugdb 0.23.0 (nixpkgs has 0.17.1) with `withExtensions`, which links chosen extensions (json, fts, vector, neo4j) into lbug and liblbug.
- [`librepo`](overrides/librepo.nix): librepo with HTML API docs (doc output), separate debug info and FindLibrepo.cmake.
- [`libsolv`](overrides/libsolv.nix): libsolv with Debian repository support (deb2solv, testcase Debian solving).
- [`llm-agents.agentsview`](llm-agents-overrides/agentsview.nix): agentsview with its `cmd/agentsview` Go tests run at build time (llm-agents skips them).
- [`llm-agents.open-code-review`](llm-agents-overrides/open-code-review.nix): open-code-review with git on the `ocr` wrapper's PATH and its Claude Code plugin (`passthru.claudeCodePlugin`).
<!-- END OVERRIDES -->

## Contributing

[AGENTS.md](AGENTS.md) covers layout and conventions, and
[docs/upstreaming.md](docs/upstreaming.md) the nixpkgs and llm-agents.nix
rules this repo checks. Run `nix fmt`, `nix run .#update-docs` and
`nix flake check` before opening a pull request.

## License

MIT, see [LICENSE](LICENSE). Packaged software keeps its own license, listed
in each package's `meta.license`. Files adapted from other projects are
listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
