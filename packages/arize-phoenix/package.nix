# Arize Phoenix (`phoenix serve`): self-hosted LLM observability, packaged from
# the upstream PyPI wheel, which already carries the built React UI.
#
# Phoenix needs libraries nixpkgs lacks (sqlean, bashkit) or ships older
# (graphql-core, strawberry-graphql, sqlglot, fastapi, fastmcp-slim);
# those are defined inline from their own wheels, as in ../openviking-server.
# sqlalchemy stays on nixpkgs' 2.0 (upstream asks 2.1), which migrates and
# serves fine.
#
# The wheels are tied to CPython 3.14 (`cp314`) and x86_64 glibc; when
# nixpkgs moves python3, `pythonImportsCheck` fails and the tags need a bump.
{
  lib,
  fetchPypi,
  stdenv,
  fetchurl,
  python3,
  autoPatchelfHook,
  arize-phoenix-client,
  arize-phoenix-evals,
  arize-phoenix-otel,
  nix-update-script,
}:

let
  # The openinference pins evals needs; see ../arize-phoenix-evals.
  py = python3.pkgs.overrideScope arize-phoenix-evals.pythonOverrides;

  # Build a wheel nixpkgs does not ship or ships too old. The runtime
  # dependency gate is off because the pins cross-reference each other.
  mkWheel =
    {
      pname,
      version,
      url,
      hash,
      deps ? [ ],
      binary ? false,
      imports ? [ ],
    }:
    py.buildPythonPackage {
      inherit pname version;
      format = "wheel";
      src = fetchurl { inherit url hash; };
      dependencies = deps;
      dontCheckRuntimeDeps = true;
      doCheck = false;
      nativeBuildInputs = lib.optionals binary [ autoPatchelfHook ];
      buildInputs = lib.optionals binary [ stdenv.cc.cc.lib ];
      pythonImportsCheck = imports;
    };

  # Python-bundled SQLite with the sqlean extensions (regexp, time, ...),
  # imported as `sqlean` by phoenix.db.engines.
  arize-phoenix-sqlean = mkWheel {
    pname = "arize-phoenix-sqlean";
    version = "0.2.1";
    url = "https://files.pythonhosted.org/packages/e4/be/3a65c3db6ad72c68c026d8413f65ef0a6e9d7ba850e60a9b1c47cbea360f/arize_phoenix_sqlean-0.2.1-cp314-cp314-manylinux_2_28_x86_64.whl";
    hash = "sha256-GRmKGLtAx3SajohOlLMqeDno0Q2b8T3NY6LKJYrq9pQ=";
    binary = true;
    imports = [ "sqlean" ];
  };

  # Sandboxed bash for the Phoenix agent's shell tool (abi3 pyo3 wheel).
  bashkit = mkWheel {
    pname = "bashkit";
    version = "0.19.0";
    url = "https://files.pythonhosted.org/packages/2b/55/200c20eb641592efb5fb97882a191cfc2964ee6b3a2338299b8db1032b26/bashkit-0.19.0-cp39-abi3-manylinux_2_17_x86_64.manylinux2014_x86_64.whl";
    hash = "sha256-tV2S7mh0dTeLGb4V+3e5+4o1T5pFfpSgjiKDhdCxfUs=";
    binary = true;
    imports = [ "bashkit" ];
  };

  graphql-core = mkWheel {
    pname = "graphql-core";
    version = "3.3.0";
    url = "https://files.pythonhosted.org/packages/0c/13/03fb01b3581134cc30d7dd3fb8a9c429267574ace881a9e72c2f57896ee9/graphql_core-3.3.0-py3-none-any.whl";
    hash = "sha256-03+sbvTfw+ql2qWdy0mNfLsRhDnSQJk8aP3cTLG63kQ=";
    imports = [ "graphql" ];
  };

  strawberry-graphql = mkWheel {
    pname = "strawberry-graphql";
    version = "0.335.0";
    url = "https://files.pythonhosted.org/packages/bc/88/f8c81e01f2be2655a65804b1f9ab9b4b38578471462ce03074e37720e91c/strawberry_graphql-0.335.0-py3-none-any.whl";
    hash = "sha256-2396uryUU2fIG/w5NsWxoHGAIfxvm0EzSLptmKX/hg0=";
    deps = [
      graphql-core
      py.cross-web
      py.typing-extensions
      py.python-dateutil
      py.packaging
    ];
    imports = [ "strawberry" ];
  };

  sqlglot = mkWheel {
    pname = "sqlglot";
    version = "30.21.0";
    url = "https://files.pythonhosted.org/packages/7e/93/acaa0862f841051e490326c1fc8c61d618d2df26f9e7aed26c331419ab15/sqlglot-30.21.0-py3-none-any.whl";
    hash = "sha256-gW0aSBW3Vis5du/MC1Yckop0P5du/Q+4rW23pblsBp4=";
    imports = [ "sqlglot" ];
  };

  # phoenix.server.app imports `fastapi.telemetry`, new in 0.142 (nixpkgs: 0.141).
  fastapi = mkWheel {
    pname = "fastapi";
    version = "0.142.0";
    url = "https://files.pythonhosted.org/packages/7c/d6/c5bc445b65d62ee277fe1d7db068f248d4c0430791d00e095cffc7ac9245/fastapi-0.142.0-py3-none-any.whl";
    hash = "sha256-pC2lLsdE57DooOpuDLxyksbfPLvahgapGuz1wWaxVto=";
    deps = with py; [
      annotated-doc
      opentelemetry-api
      pydantic
      starlette
      typing-extensions
      typing-inspection
    ];
    imports = [ "fastapi" ];
  };

  # nixpkgs' fastmcp-slim is 3.x and marked broken with mcp 2, so Phoenix
  # takes upstream's 4.x.
  fastmcp-slim =
    let
      kvExtras =
        py.py-key-value-aio.optional-dependencies.filetree
        ++ py.py-key-value-aio.optional-dependencies.keyring
        ++ py.py-key-value-aio.optional-dependencies.memory;
      client =
        (with py; [
          authlib
          exceptiongroup
          httpx2
          opentelemetry-api
          py-key-value-aio
          starlette
        ])
        ++ kvExtras
        ++ [
          py.mcp
          py.mcp-types
        ];
      server =
        (with py; [
          authlib
          cyclopts
          griffelib
          joserfc
          jsonref
          jsonschema-path
          openapi-pydantic
          packaging
          py-key-value-aio
          pyperclip
          python-multipart
          pyyaml
          starlette
          uncalled-for
          uvicorn
          watchfiles
          websockets
        ])
        ++ kvExtras;
    in
    (mkWheel {
      pname = "fastmcp-slim";
      version = "4.0.0";
      url = "https://files.pythonhosted.org/packages/2c/4b/7bc65d74cc93684ec8b10d49a51fa14c5e4aa3a08120c7001a85bd2a159a/fastmcp_slim-4.0.0-py3-none-any.whl";
      hash = "sha256-dSWa2AM68BH5JvS5nNqc4IC3hT+YMdOPIFajkpCOEcI=";
      deps =
        (with py; [
          platformdirs
          pydantic-settings
          python-dotenv
          rich
          typing-extensions
        ])
        ++ client
        ++ server;
      imports = [ "fastmcp" ];
    }).overridePythonAttrs
      (old: {
        passthru = (old.passthru or { }) // {
          optional-dependencies = { inherit client server; };
        };
      });

  # Phoenix declares anthropic <2; nixpkgs is at 2.x. 1.9.0 also meets
  # pydantic-ai-slim's anthropic>=1.9.0.
  anthropic = py.anthropic.overridePythonAttrs (old: rec {
    version = "1.9.0";
    pyproject = null;
    format = "wheel";
    build-system = [ ];
    postPatch = "";
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/15/2a/67c1b2ddf91be3112856ed74b96d1576f00dd423e4f20bb251aa144fbd6b/anthropic-${version}-py3-none-any.whl";
      hash = "sha256-p/4FqeS3IRO5NFAWmN9dVkhKyJ8FZ38PeT+L/dsVz/8=";
    };
    doCheck = false;
    # Upstream's changelog reads src.tag, which a wheel src lacks.
    meta = old.meta // {
      changelog = "https://github.com/anthropics/anthropic-sdk-python/releases/tag/v${version}";
    };
  });

  # nixpkgs' pydantic-ai-slim takes fastmcp-slim (3.x, broken with mcp 2) and
  # anthropic as arguments; both are replaced by Phoenix's.
  pydantic-ai-slim = py.pydantic-ai-slim.override {
    inherit fastmcp-slim anthropic;
  };

  # Sandbox interpreter for the MCP "code mode" (imported lazily).
  pydantic-monty-client = mkWheel {
    pname = "pydantic-monty-client";
    version = "1.1.0";
    url = "https://files.pythonhosted.org/packages/96/c0/a1a27e5488256a9b2ab6e093ef295d404c1c618d9b9b0b6aba95e3aacd20/pydantic_monty_client-1.1.0-cp314-cp314-manylinux_2_28_x86_64.whl";
    hash = "sha256-2E2l3N9V6IuEoHjrsqnCsmXC9ngFB6XZaX3KnrdB0O0=";
    deps = [ py.typing-extensions ];
    binary = true;
  };

  pydantic-monty-runtime = mkWheel {
    pname = "pydantic-monty-runtime";
    version = "1.1.0";
    url = "https://files.pythonhosted.org/packages/59/60/b2ee672278e291a05fec28f5e50906e2ccfff5899df4cd949693b495175e/pydantic_monty_runtime-1.1.0-py3-none-manylinux_2_28_x86_64.whl";
    hash = "sha256-fO5DA5JK1EqFjsPv3eQSPK2/AyyyMAai0mDHPWh0jWA=";
    binary = true;
  };

  pydantic-monty = mkWheel {
    pname = "pydantic-monty";
    version = "1.1.0";
    url = "https://files.pythonhosted.org/packages/71/3e/d54b8ad5f196efa2d8fbb664e1913b4a46677868c2402b697606ab9acce0/pydantic_monty-1.1.0-py3-none-any.whl";
    hash = "sha256-UQN+95CFNbSXlKcElLgfMr09cKV1YAsShalhpO6DgxU=";
    deps = [
      pydantic-monty-client
      pydantic-monty-runtime
    ];
  };

  phoenixLibs = {
    client = arize-phoenix-client.override { python3Packages = py; };
    otel = arize-phoenix-otel.override { python3Packages = py; };
    evals = arize-phoenix-evals.override { python3Packages = py; };
  };
in
py.buildPythonApplication (finalAttrs: {
  pname = "arize-phoenix";
  version = "20.26.0";
  format = "wheel";

  src = fetchPypi {
    pname = "arize_phoenix";
    inherit (finalAttrs) version;
    format = "wheel";
    dist = "py3";
    python = "py3";
    hash = "sha256-9XHWwiwbp27IrQaADMsdO+33oPgkJyl1AT+Xnm4xmkU=";
  };

  dependencies =
    (with py; [
      aioitertools
      alembic
      authlib
      cachetools
      certifi
      aiosqlite
      email-validator
      grpc-interceptor
      grpcio
      httpx
      h2
      jinja2
      jmespath
      joserfc
      jsonpath-ng
      jsonschema
      ldap3
      numpy
      openinference-instrumentation
      openinference-instrumentation-openai
      openinference-semantic-conventions
      opentelemetry-exporter-otlp
      opentelemetry-proto
      opentelemetry-sdk
      orjson
      pandas
      prometheus-client
      psutil
      pyarrow
      pydantic
      pystache
      python-dateutil
      python-multipart
      pyyaml
      snowballstemmer
      sqlalchemy
      starlette
      tqdm
      typing-extensions
      uvicorn
      wrapt
    ])
    ++ (
      let
        extras = pydantic-ai-slim.optional-dependencies;
      in
      extras.anthropic ++ extras.bedrock ++ extras.google ++ extras.mcp ++ extras.openai
    )
    ++ fastmcp-slim.optional-dependencies.client
    ++ fastmcp-slim.optional-dependencies.server
    ++ [
      anthropic
      fastmcp-slim
      pydantic-ai-slim
      arize-phoenix-sqlean
      bashkit
      fastapi
      graphql-core
      py.mcp-types
      pydantic-monty
      sqlglot
      strawberry-graphql
      phoenixLibs.client
      phoenixLibs.otel
      phoenixLibs.evals
    ];

  # Upstream pins versions newer than the locked nixpkgs.
  dontCheckRuntimeDeps = true;
  doCheck = false;

  # phoenix.config creates its working directory at import time.
  env.PHOENIX_WORKING_DIR = "/build/phoenix";

  # Upstream binds the OTLP/gRPC collector to "[::]" with no setting. Read
  # PHOENIX_GRPC_HOST instead (default unchanged); IPv6 literals need brackets.
  postInstall = ''
    substituteInPlace "$out/${py.python.sitePackages}/phoenix/server/grpc_server.py" \
      --replace-fail 'add_secure_port(f"[::]:{self._port}"' \
        'add_secure_port(f"{__import__('"'"'os'"'"').environ.get('"'"'PHOENIX_GRPC_HOST'"'"', '"'"'[::]'"'"')}:{self._port}"' \
      --replace-fail 'add_insecure_port(f"[::]:{self._port}")' \
        'add_insecure_port(f"{__import__('"'"'os'"'"').environ.get('"'"'PHOENIX_GRPC_HOST'"'"', '"'"'[::]'"'"')}:{self._port}")'
  '';

  pythonImportsCheck = [
    "phoenix.server.main"
    "phoenix.server.app"
  ];

  passthru = {
    category = "Observability";
    updateScript = nix-update-script {
      extraArgs = [
        "--url"
        "mirror://pypi/a/arize_phoenix"
      ];
    };
    inherit (phoenixLibs) client otel evals;
  };

  meta = {
    description = "Self-hosted LLM tracing, evaluation and prompt management from Arize";
    homepage = "https://github.com/Arize-ai/phoenix";
    changelog = "https://github.com/Arize-ai/phoenix/releases/tag/arize-phoenix-v${finalAttrs.version}";
    license = lib.licenses.elastic20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    maintainers = with lib.maintainers; [ jylhis ];
    mainProgram = "phoenix";
    platforms = [ "x86_64-linux" ];
  };
})
