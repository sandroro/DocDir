{ stdenvNoCC
, redo-apenwarr
, libxml2
, jqWrapper
, coreutils
, makeWrapper
, lib
, pandoc
, plantuml
, ditaa
, html-tidy
, rsync
, csv2json
, graphviz
, file
, yaml2xml
, yaml2json
, jqPkgs
, libxslt
, time
, redo-c
, shellcheck
, lua
, luajit
, jing
, pikchr
, docdir-hash
, core
, store-add-item
, findutils
, saxon
, getopt
, rnv
}:
let

  jq = jqWrapper.override {
    plugins = with jqPkgs; [ json2xml array2tbl url ];
  };

  scripts = [
    { name = "docdir-install"; libs = [ ]; }
    { name = "docdir-store-dump"; libs = [ getopt findutils core saxon ]; }
    { name = "docdir--store-include"; libs = [ saxon ]; }
  ];

  redos = [
    { name = "check.do"; libs = [ findutils jing ]; }
    { name = "default.do"; libs = [ core ditaa libxslt plantuml graphviz pikchr ]; }
    { name = "default.xml.do"; libs = [ core ]; }
  ];

  self = stdenvNoCC.mkDerivation {
    name = "docdir-compile-workdir";
    src = ./.;
    doCheck = true;
    doInstallCheck = true;
    nativeBuildInputs = [
      makeWrapper
      jing
      redo-apenwarr
      shellcheck
    ] ++ (lib.concatMap (sh: sh.libs) (scripts ++ redos));
    checkInputs = [
      # test custom do-files
      yaml2json
      jq
    ];

    buildInputs = [
      # lua version has to match with pandoc used lua version
      lua
      lua.pkgs.dd-uri-c14n
      (luajit.withPackages (ps: with ps; [ amalg dkjson dd-uri-c14n ]))
    ];

    DOCDIR_CORE_LIB = "${core}/lib/docdir-core";

    postFixup = ''
      patchShebangs $out/lib/docdir-compile-workdir/redo/*

      sed -i $out/lib/docdir-compile-workdir/redo/docdir.bash \
        -e "s,\$DOCDIR_CORE_LIB,${self.DOCDIR_CORE_LIB},g" \
        -e "s,\$DOCDIR_COMPILE_WORKDIR_LIB,$out/lib/docdir-compile-workdir,g" \
        -e "s,\(pandoc \),LUA_PATH=\"$LUA_PATH\" LUA_CPATH=\"$LUA_CPATH\" ${pandoc}/bin/\1,g" \
        -e 's, \(tidy \),${html-tidy}/bin/\1,g'

      sed -i $out/lib/docdir-compile-workdir/redo/default.xml.do \
        -e "s,\$DOCDIR_COMPILE_WORKDIR_LIB,$out/lib/docdir-compile-workdir,g" \
        -e 's,\(xmllint \),${libxml2}/bin/\1,g' \
        -e 's,\(yaml2xml \),${yaml2xml}/bin/\1,g' \
        -e 's,\(xsltproc \),${libxslt}/bin/\1,g' \
        -e 's,\(jq \),${jq}/bin/\1,g' \
        -e 's,(\(file \),(${file}/bin/\1,g' \
        -e 's,\(lua \),${luajit}/bin/\1,g' \
        -e 's,\(csv2json \),${csv2json}/bin/\1,g' \
        -e 's,\(docdir-hash \),${docdir-hash}/bin/\1,g' \
        -e 's,\(docdir--store-add-item\),${store-add-item}/bin/\1,g'

      sed -i $out/lib/docdir-compile-workdir/redo/default.complete.do \
        -e 's,\(docdir--store-add-item\),${store-add-item}/bin/\1,g'

    '' + lib.concatStrings [
      (lib.concatMapStrings
        (sh: ''
          wrapProgram $out/bin/${sh.name} \
            --set PATH ${lib.makeBinPath (sh.libs ++ [ coreutils "$out" ])} \
            --set DOCDIR_CORE_LIB ${self.DOCDIR_CORE_LIB} \
            --set DOCDIR_COMPILE_WORKDIR_LIB "$out/lib/docdir-compile-workdir"
        '')
        scripts)

      (lib.concatMapStrings
        (sh: ''
          wrapProgram $out/lib/docdir-compile-workdir/redo/${sh.name} \
            --prefix PATH ":" ${lib.makeBinPath (sh.libs ++ [ "$out/bin" ])} \
            --set DOCDIR_COMPILE_WORKDIR_LIB "$out/lib/docdir-compile-workdir"
        '')
        redos)
    ];

    passthru.mkDerivation = lib.makeOverridable ({ src, dname ? src.dname, schemas ? (lib.attrByPath [ "schemas" ] [ ] src), nativeBuildInputs ? [ ], enableParallelBuilding ? false, meta ? { }, ... } @args:
      stdenvNoCC.mkDerivation ({
        inherit dname schemas;

        name = "dd-store-${dname}";
        meta = lib.recursiveUpdate
          {
            schedulingPriority =
              (lib.attrByPath [ "meta" "schedulingPriority" ] 100 src) - 1;
          }
          meta;

        # out is the store - at least one "out" output is necessary (https://github.com/NixOS/nixpkgs/issues/16182)
        outputs = [ "out" "dir" ];

        nativeBuildInputs = nativeBuildInputs ++ [
          jing
          redo-c
          rsync
          self
          core
          time
        ]
          ++ lib.optionals (src ? propagatedNativeBuildInputs) src.propagatedNativeBuildInputs;

        configurePhase = ''
          find . -type f -executable -name "*.do" \
          | while read file; do patchShebangs "$file"; done
          docdir-install
          if [ ! -f alias.txt ]; then
            echo '${dname}' > alias.txt
          fi
        '';
        buildPhase = ''
          runHook preBuild
          command time redo -s -j $NIX_BUILD_CORES
          runHook postBuild
        '';
        checkPhase =
          let
            all = core.buildSchema schemas;
          in
          ''
            runHook preCheck
            export SCHEMA_ALL="${all}"
            redo -s check
            runHook postCheck
          '';
        installPhase = ''
          runHook preInstall
          mkdir -p $out $dir
          # moves all files in store/ except for . and ..
          mv store/{*,.[^.],.??*} $out
          rsync -rl --include='fragment.xml' --include='item.xml' --include='subfragments.xml' --include='annotation.xml' --include='object' --include='*/' --exclude='*' . $dir
          # redo fragment.xml respects symlinks, so we have to keep them
          find . -type l -exec cp --parents -a \{\} $dir \;
          runHook postInstall
        '';
      } // removeAttrs args [ "nativeBuildInputs" "meta" ]));

    passthru.mkDerivationFull = { src, dname ? src.dname, schemas ? src.schemas, buildInputs ? [ ], meta ? { }, ... } @args:
      stdenvNoCC.mkDerivation ({
        inherit dname schemas;
        name = "dd-full-${dname}";
        meta = lib.recursiveUpdate
          {
            schedulingPriority = src.meta.schedulingPriority - 1;
          }
          meta;
        dontUnpack = true;
        doCheck = true;
        outputs = [ "out" "objects" ];
        buildInputs = [
          self
        ] ++ buildInputs;

        buildPhase = ''
          runHook preBuild
          docdir-store-dump "${src}" > 1.xml
          time {
            ${saxon}/bin/saxon 1.xml "${./lib/full}/check-alias.xslt" > 2.xml
            ${saxon}/bin/saxon 2.xml "${./lib/full}/check-uniqueID.xslt"
          } | ${core}/bin/docdir-c14n > fragment.full.xml

          runHook postBuild
        '';
        checkPhase =
          let
            all = core.buildSchema schemas;
          in
          ''
            runHook preCheck

            xml-diff() {
              if ! diff -q "$1" "$2" ; then
                echo "pretty printed diff:"
                ${libxml2}/bin/xmllint --format "$1" > 1
                ${libxml2}/bin/xmllint --format "$2" > 2
                diff 1 2
                exit 1
              fi
            }
            xml-diff fragment.full.xml  1.xml

            echo "checking inverse"
            ${saxon}/bin/saxon  fragment.full.xml "${./lib/full/inverse-check.xslt}" | ${core}/bin/docdir-c14n  > inv.xml
            xml-diff 1.xml inv.xml
            ${rnv}/bin/rnv -q '${all}' fragment.full.xml
            runHook postCheck
          '';
        installPhase = ''
          runHook preInstall
          mkdir -p "$out" "$objects"
          cp -t "$out" fragment.full.xml
          cp -r --dereference -t "$objects" '${src}/objects/.'
          ln -s "$objects" "$out/objects"
          mkdir -p "$out/nix-support"
          echo "doc full $out/fragment.full.xml" > "$out/nix-support/hydra-build-products"
          runHook postInstall
        '';
      } // removeAttrs args [ "buildInputs" "meta" ]);
  };
in
self
