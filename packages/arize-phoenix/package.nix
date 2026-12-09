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

  # phoenix.db.types.evaluators imports `jsonpath_ng.jsonpath.Wildcard`,
  # missing from nixpkgs' 1.8.0 (upstream asks >=1.16). Replacing it in the
  # scope would rebuild half of python (and run their tests), so jsonschema's
  # copy stays in the closure and this one comes first on the path.
  jsonpath-ng = mkWheel {
    pname = "jsonpath-ng";
    version = "1.17.0";
    url = "https://files.pythonhosted.org/packages/4e/07/f775b290a5708098c6555454b3a2525b6836c566866879c073efb52d4af5/jsonpath_ng-1.17.0-py3-none-any.whl";
    hash = "sha256-WkTB0KAtP4MiglakqH/KsBf4Q78+DAkaW7AFT6iUMds=";
    deps = [ py.ply ];
    imports = [ "jsonpath_ng" ];
  };

  graphql-core = mkWheel {
    pname = "graphql-core";
    version = "3.3.2";
    url = "https://files.pythonhosted.org/packages/9b/c0/dec5c3a96d9e47c7aaaa6a062e065e6c738d67d11a9cda15705592f45409/graphql_core-3.3.2-py3-none-any.whl";
    hash = "sha256-2D9J7hjS24n7V12rb/76iqG/X2Df+KZ4Hbb2NCAEE0g=";
    imports = [ "graphql" ];
  };

  strawberry-graphql = mkWheel {
    pname = "strawberry-graphql";
    version = "0.341.2";
    url = "https://files.pythonhosted.org/packages/d6/a8/46312ba316ff70cda1fb8052572f2b488d117a96fa74c3ab29f58cd570c0/strawberry_graphql-0.341.2-py3-none-any.whl";
    hash = "sha256-c+nEz14v3dUi0nQUkab7unD5QNlFqwpAFSsvrfJtmok=";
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
      version = "4.2.7";
      url = "https://files.pythonhosted.org/packages/09/13/8abd4c32f4cc2cda25b0d48414e20ccb70662489857a58afb02e73912317/fastmcp_slim-4.2.7-py3-none-any.whl";
      hash = "sha256-C5Jo0cMINPGeykVR0BoauEWJ/o0SgjLWwFLc8zqUhzc=";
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

  # Phoenix needs pydantic-ai-slim >= 2.71 (nixpkgs: 2.54), built from the
  # wheels; pydantic-graph is pinned to the same version. nixpkgs' version
  # also takes fastmcp-slim (3.x, broken with mcp 2) and anthropic as
  # arguments; both are replaced by Phoenix's.
  pydantic-graph = py.pydantic-graph.overridePythonAttrs (old: rec {
    version = "2.71.0";
    pyproject = null;
    format = "wheel";
    build-system = [ ];
    sourceRoot = null;
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/20/c2/4d541c4c29c5e79e6947ce6a8816b4bf0c9f14caa661c59be5e4e2e54721/pydantic_graph-${version}-py3-none-any.whl";
      hash = "sha256-X8Yx/xFbK3xt68DtXk10jzk6nSHP/lL4sMl71bIjFnc=";
    };
    meta = old.meta // {
      changelog = "https://github.com/pydantic/pydantic-ai/releases/tag/v${version}";
    };
  });

  pydantic-ai-slim =
    (py.pydantic-ai-slim.override {
      inherit fastmcp-slim anthropic pydantic-graph;
    }).overridePythonAttrs
      (old: rec {
        version = "2.71.0";
        pyproject = null;
        format = "wheel";
        build-system = [ ];
        sourceRoot = null;
        src = fetchurl {
          url = "https://files.pythonhosted.org/packages/dd/72/39d146efd165d43f6b7e3d37ac171d86428b52ff96f18f920a92b1b72e78/pydantic_ai_slim-${version}-py3-none-any.whl";
          hash = "sha256-mtNkr/e7+cl5GdA3xhk96X19Y5IoTMt+hWrIzDeiLYU=";
        };
        meta = old.meta // {
          changelog = "https://github.com/pydantic/pydantic-ai/releases/tag/v${version}";
        };
      });

  # Sandbox interpreter for the MCP "code mode" (imported lazily).
  pydantic-monty-client = mkWheel {
    pname = "pydantic-monty-client";
    version = "1.5.0";
    url = "https://files.pythonhosted.org/packages/77/0a/e6cd1e46649a7026146790c72f136b2e8b552dbe8c3946d80f903e5753ed/pydantic_monty_client-1.5.0-cp314-cp314-manylinux_2_28_x86_64.whl";
    hash = "sha256-GsDAh/yO5ISAyoLtUPPsdQmDkDXtMA4aDUQaf6fsr1Y=";
    deps = [ py.typing-extensions ];
    binary = true;
  };

  pydantic-monty-runtime = mkWheel {
    pname = "pydantic-monty-runtime";
    version = "1.5.0";
    url = "https://files.pythonhosted.org/packages/26/cf/4bf3b742486e1cd6b019571bfbfaf1ad1ee1a13eeb293d6cfe32fda10e78/pydantic_monty_runtime-1.5.0-py3-none-manylinux_2_28_x86_64.whl";
    hash = "sha256-vz4L7tyV1AHKrYeW3N07OF46md88mDg12hPh99ygTZ8=";
    binary = true;
  };

  pydantic-monty = mkWheel {
    pname = "pydantic-monty";
    version = "1.5.0";
    url = "https://files.pythonhosted.org/packages/42/45/d1367abaf39dc27ff3836fdc1ac7a97b19047aa8948d0567a3165134f039/pydantic_monty-1.5.0-py3-none-any.whl";
    hash = "sha256-pjn8JiN/OMZpQXUvXnljHxWxOT4PDvEJ+Rg6LIuyC3U=";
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
  version = "22.2.0";
  format = "wheel";

  src = fetchPypi {
    pname = "arize_phoenix";
    inherit (finalAttrs) version;
    format = "wheel";
    dist = "py3";
    python = "py3";
    hash = "sha256-waqoUj23IcjE10kgmBtzMm6RHi2gV7VbeXv/FnoNlKE=";
  };

  dependencies = [
    jsonpath-ng
  ]
  ++ (with py; [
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
  catchConflicts = false;

  # phoenix.config creates its working directory at import time.
  env.PHOENIX_WORKING_DIR = "/build/phoenix";

  # nixpkgs' opentelemetry-semantic-conventions (0.64b0) has no Schemas.V1_44_0;
  # the enum member is only this URL.
  postInstall = ''
    substituteInPlace "$out/${py.python.sitePackages}/phoenix/server/telemetry.py" \
      --replace-fail 'Schemas.V1_44_0.value' '"https://opentelemetry.io/schemas/1.44.0"'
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
