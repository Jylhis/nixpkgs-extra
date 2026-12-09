# Python side of OpenHands: the OpenHands software-agent-sdk wheels and one
# interpreter env that carries the `agent-server` and `uvicorn` binaries the
# Agent Canvas launcher runs. Internal: it is called by ../openhands and never
# exported. `passthru.pythonOverrides` adds the wheels to a python package set.
{
  lib,
  fetchurl,
  python3,
}:

let
  sdkHomepage = "https://github.com/OpenHands/software-agent-sdk";

  pythonOverrides =
    final: prev:
    let
      # Build a PyPI wheel nixpkgs does not ship.
      mkWheel =
        {
          pname,
          version,
          url,
          hash,
          description,
          imports,
          deps ? [ ],
          relax ? [ ],
          remove ? [ ],
          license ? lib.licenses.mit,
          homepage ? sdkHomepage,
        }:
        final.buildPythonPackage {
          inherit pname version;
          format = "wheel";
          src = fetchurl { inherit url hash; };
          dependencies = deps;
          # Upstream pins newer releases than nixpkgs carries; the versions
          # below were found to work with the older ones.
          pythonRelaxDeps = relax;
          pythonRemoveDeps = remove;
          doCheck = false;
          pythonImportsCheck = imports;
          meta = {
            inherit description homepage license;
            sourceProvenance = [ lib.sourceTypes.fromSource ];
            maintainers = with lib.maintainers; [ jylhis ];
          };
        };
    in
    {
      # nixpkgs moved mcp to 2.x and marks fastmcp-slim (hence fastmcp, which
      # openhands-sdk needs) broken against it; fastmcp needs the 1.x API.
      mcp = final.mcp_1;

      openhands-sdk = mkWheel {
        pname = "openhands-sdk";
        version = "1.62.0";
        url = "https://files.pythonhosted.org/packages/81/d5/f4aa93b38330f280966faaad78279af618f1b54c79cf6dec88c17fefe8b8/openhands_sdk-1.62.0-py3-none-any.whl";
        hash = "sha256-H/CD9b/2CQxuPwU27S0+r/IUVTbOVMvPUPNWYWdYcGU=";
        description = "OpenHands Software Agent SDK core library";
        imports = [ "openhands.sdk" ];
        deps = with final; [
          agent-client-protocol
          deprecation
          fakeredis
          fastmcp
          filelock
          httpx
          jsonschema
          joserfc
          litellm
          pillow
          pydantic
          python-frontmatter
          python-json-logger
          tenacity
          tree-sitter
          tree-sitter-bash
          websockets
        ];
        relax = [
          "fakeredis"
          "fastmcp"
          "litellm"
          "pydantic"
          "python-json-logger"
        ];
        # lmnr is imported lazily, only with LMNR_* env.
        remove = [ "lmnr" ];
      };

      openhands-tools = mkWheel {
        pname = "openhands-tools";
        version = "1.62.0";
        url = "https://files.pythonhosted.org/packages/f7/a5/6fa1386eeef2c614c2eb1c121784c83a6f7631822c538bd394bf398a1448/openhands_tools-1.62.0-py3-none-any.whl";
        hash = "sha256-pMoQCdUOn7y1Y5BLQ5LFLdW4ViMxOCsCKE01VOzrNpk=";
        description = "OpenHands Software Agent SDK tools: terminal, file editor, task tracker";
        imports = [ "openhands.tools" ];
        deps = with final; [
          openhands-sdk
          binaryornot
          cachetools
          func-timeout
          libtmux
          psutil
          pydantic
          tree-sitter
          tree-sitter-bash
        ];
        relax = [ "pydantic" ];
        # Imported lazily and heavy. Without browser-use the browser tool is
        # unavailable; tom-swe backs an optional agent.
        remove = [
          "browser-use"
          "tom-swe"
        ];
      };

      openhands-agent-server = mkWheel {
        pname = "openhands-agent-server";
        version = "1.62.0";
        url = "https://files.pythonhosted.org/packages/e8/a9/16c018d532c56d4954368344495db3bc7746db40104325de55239932b7cd/openhands_agent_server-1.62.0-py3-none-any.whl";
        hash = "sha256-5N9qrLV8IJ1xrqJnOWV90Qw2xfSS8VWxbMEqYiSvsp8=";
        description = "OpenHands agent server: REST and WebSocket API around the SDK";
        imports = [ "openhands.agent_server" ];
        deps = with final; [
          openhands-sdk
          openhands-tools
          aiosqlite
          alembic
          docker
          fastapi
          openai
          opentelemetry-sdk
          pydantic
          sqlalchemy
          uvicorn
          websockets
          wsproto
        ];
        relax = [
          "alembic"
          "openai"
          "pydantic"
          "sqlalchemy"
          "uvicorn"
        ];
      };

      openhands-workspace = mkWheel {
        pname = "openhands-workspace";
        version = "1.62.0";
        url = "https://files.pythonhosted.org/packages/3d/9f/c0dd82a8ce87b1df3d29c299bd62d606cb1cd38ac50f4b81d2adb650c3b6/openhands_workspace-1.62.0-py3-none-any.whl";
        hash = "sha256-y7ZBXlm/37mSK4K5PzuvWl7Y8Ozje7aV88B9kTzou5Q=";
        description = "OpenHands workspace implementations (Docker, remote, cloud)";
        imports = [ "openhands.workspace" ];
        deps = with final; [
          openhands-sdk
          openhands-agent-server
          pydantic
        ];
        relax = [ "pydantic" ];
      };

      openhands-automation = mkWheel {
        pname = "openhands-automation";
        version = "1.32.1";
        url = "https://files.pythonhosted.org/packages/a6/76/5f648e928577db4ef75774ea13b75b7e3cff4b6fec83c848ff052d5dc0aa/openhands_automation-1.32.1-py3-none-any.whl";
        hash = "sha256-TqqZF/iOU8+95HwwImXmHdaS4/iLJC7J7vqn0pAbOBs=";
        description = "OpenHands automation service: scheduled and event-driven agent runs";
        homepage = "https://github.com/OpenHands/OpenHands";
        imports = [ "openhands.automation" ];
        deps = with final; [
          openhands-sdk
          openhands-workspace
          aiosqlite
          aiohttp
          alembic
          asyncpg
          boto3
          cachetools
          croniter
          fastapi
          google-cloud-storage
          httpx
          jmespath
          pg8000
          prometheus-client
          pydantic
          pydantic-settings
          pyjwt
          python-json-logger
          pyyaml
          slack-sdk
          sqlalchemy
          starlette
          tenacity
          tzdata
          uvicorn
        ];
        relax = [ ];
        # GCP only, imported lazily.
        remove = [ "cloud-sql-python-connector" ];
      };
    };

  python = python3.override {
    self = python;
    packageOverrides = pythonOverrides;
  };

  # `agent-server` and `uvicorn` (openhands.automation.app:app) in one env.
  env = python.withPackages (ps: [
    ps.openhands-agent-server
    ps.openhands-tools
    ps.openhands-workspace
    ps.openhands-automation
  ]);
in
env.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    inherit pythonOverrides env;
  };
})
