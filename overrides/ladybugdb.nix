# ladybugdb 0.23.0 (nixpkgs has 0.17.1) with `withExtensions`, which links chosen extensions (json, fts, vector, neo4j) into lbug and liblbug.
#
# Usage: pkgs.ladybugdb.withExtensions (e: [ e.fts e.json ]). The chosen
# extensions load when a database opens. `INSTALL <name>` and `LOAD <name>`
# still look for a downloaded file under ~/.lbdb, so leave them out: LOAD
# fails with "has not been installed" on a linked extension.
#
# The update app does not cover overrides: bump version and hash by hand.
# Drop version, src and openssl once nixpkgs ships 0.23.0 with submodules.
{ final, prev }:
let
  inherit (prev) lib;

  known = [
    "json"
    "fts"
    "vector"
    "neo4j"
  ];

  mk =
    extensions:
    assert lib.assertMsg (lib.all (e: lib.elem e known) extensions)
      "ladybugdb.withExtensions: unknown extension in [ ${lib.concatStringsSep " " extensions} ], known: ${lib.concatStringsSep " " known}";
    prev.ladybugdb.overrideAttrs (
      finalAttrs: old: {
        version = "0.23.0";

        src = final.fetchFromGitHub {
          owner = "LadybugDB";
          repo = "ladybug";
          tag = "v${finalAttrs.version}";
          fetchSubmodules = true;
          hash = "sha256-bcnAiGOOZis7VBkUYnVb189CSZl/2SNr6rmiK54+Ddw=";
        };

        buildInputs = (old.buildInputs or [ ]) ++ [ final.openssl ];

        # Darwin bundles the static library with libtool from cctools. Drop once nixpkgs#578503 lands.
        nativeBuildInputs =
          (old.nativeBuildInputs or [ ])
          ++ lib.optional final.stdenv.hostPlatform.isDarwin final.cctools.libtool;

        # The default jieba dictionary directory is a path inside the build
        # tree, which does not exist at run time. The install step already
        # ships the dictionary to $out/share/cppjieba/dict.
        postPatch =
          (old.postPatch or "")
          + lib.optionalString (lib.elem "fts" extensions) ''
            substituteInPlace extension/fts/src/include/function/fts_config.h \
              --replace-fail 'std::format("{}/extension/fts/build/dict", LBUG_ROOT_DIRECTORY)' \
                '"${placeholder "out"}/share/cppjieba/dict"'
          '';

        cmakeFlags =
          (old.cmakeFlags or [ ])
          ++ lib.optionals (extensions != [ ]) [
            (lib.cmakeFeature "BUILD_EXTENSIONS" (lib.concatStringsSep ";" extensions))
            (lib.cmakeFeature "EXTENSION_STATIC_LINK_LIST" (lib.concatStringsSep ";" extensions))
          ];

        passthru = (old.passthru or { }) // {
          extensions = lib.genAttrs known lib.id;
          withExtensions = f: mk (lib.unique (extensions ++ f finalAttrs.passthru.extensions));
          tests = (old.passthru.tests or { }) // {
            extensions =
              let
                withAll = finalAttrs.passthru.withExtensions (e: map (n: e.${n}) known);
              in
              final.runCommand "ladybugdb-extensions-test" { nativeBuildInputs = [ withAll ]; } ''
                export HOME="$TMPDIR"
                cat > queries.cypher <<'CYPHER'
                CALL SHOW_LOADED_EXTENSIONS() RETURN *;
                RETURN to_json({a: 1});
                CREATE NODE TABLE Doc(id INT64 PRIMARY KEY, body STRING);
                CREATE (:Doc {id: 1, body: 'cherry pie'});
                CREATE (:Doc {id: 2, body: 'banana bread'});
                CALL CREATE_FTS_INDEX('Doc', 'idx', ['body']);
                CALL QUERY_FTS_INDEX('Doc', 'idx', 'cherry') RETURN node.id;
                CREATE NODE TABLE Vec(id INT64 PRIMARY KEY, v FLOAT[3]);
                CREATE (:Vec {id: 1, v: [1.0, 0.0, 0.0]});
                CREATE (:Vec {id: 2, v: [0.0, 1.0, 0.0]});
                CALL CREATE_VECTOR_INDEX('Vec', 'vidx', 'v');
                CALL QUERY_VECTOR_INDEX('Vec', 'vidx', [0.9, 0.1, 0.0], 1) RETURN node.id;
                CYPHER
                lbug --no_agent --no_stats -m csv :memory: < queries.cypher > out.txt 2>&1 || true
                cat out.txt
                for ext in ${lib.concatStringsSep " " known}; do
                  grep -qi "^$ext,STATIC LINK" out.txt || { echo "extension $ext not linked"; exit 1; }
                done
                ! grep -qi "error" out.txt
                touch "$out"
              '';
          };
        };
      }
    );
in
mk [ ]
