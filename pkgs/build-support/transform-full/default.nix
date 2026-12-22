{ stdenvNoCC
, libxslt
, core
, pipeline
, rnv
, lib
, saxon
, libxml2
, xslt-url-parser
, time
}:
let
  common = name: src: dname: {
    inherit dname;
    name = "dd-${name}-${dname}";
    dontUnpack = true;
    doCheck = true;

    configurePhase = ''
      runHook preConfigure
      cp ${xslt-url-parser}/lib/xslt/url-parser.xslt .
      cp ${./. + "/${name}"}/* ${./lib}/* .
      mkdir -p $out/nix-support
      # saxon INPUT XSLT... runs the stylesheets one after another, each on the output of the previous one
      saxon() {
        local IN_SIZE
        IN_SIZE=$(stat -c %s "$1")
        echo "in_size $(numfmt --to=none --to-unit=Ki --format="%f" $IN_SIZE) KiB" > $out/nix-support/"$2".metrics
        ${time}/bin/time \
          -f "real %e s\nuser %U s\nsystem %S s\nmax_res %M KiB" \
          -a -o $out/nix-support/"$2".metrics \
          $SHELL -euc '
            in=$1
            shift
            while [ $# -gt 1 ]; do
              ${saxon}/bin/saxon -warnings:fatal "$in" "$1" > "chain-$1.xml"
              in=chain-$1.xml
              shift
            done
            exec ${saxon}/bin/saxon -warnings:fatal "$in" "$1"
          ' saxon "$@"
      }
      c14n() {
        ${core}/bin/docdir-c14n
      }
      xml-diff() {
        if ! diff -q "$1" "$2" ; then
          diff <(${libxml2}/bin/xmllint --format "$1") <(${libxml2}/bin/xmllint --format "$2")
          exit 1
        fi
      }
      runHook postConfigure
    '';

    installPhase = ''
      runHook preInstall
      cp --no-dereference ${src}/objects $out/
      echo "doc full $out/fragment.full.xml" > $out/nix-support/hydra-build-products
      for m in $out/nix-support/*.metrics ; do
        BASE=''${m##*/}
        awk -v run="''${BASE:0:1}" '{ $1=run"_"$1; print }' $m >> $out/nix-support/hydra-metrics
        rm $m
      done
      ${libxslt}/bin/xsltproc --stringparam stage ${name} metrics.xslt $out/fragment.full.xml >> $out/nix-support/hydra-metrics
      runHook postInstall
    '';
  };

in
{
  mkDerivationStage1 = { src, dname ? src.dname, schemas ? src.schemas, meta ? { }, ... } @args:
    let
      newSchemas = schemas ++ [ ./prep1/prep1.rnc ];
    in
    stdenvNoCC.mkDerivation ((common "prep1" src dname) // {
      schemas = newSchemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      buildPhase = ''
        runHook preBuild
        # modifies the document content (visible changes)
        saxon ${src}/fragment.full.xml 1_auto-link-shortNames.xslt 1_auto-link-glo.xslt 2_handle-txt-links.xslt 3_add-inv-relations.xslt 4_auto-bib.xslt \
        | c14n > $out/fragment.full.xml
        runHook postBuild
      '';
      checkPhase =
        let
          all = core.buildSchema newSchemas;
        in
        ''
          runHook preCheck
          saxon $out/fragment.full.xml inv.xslt \
          | c14n > inv.xml
          xml-diff ${src}/fragment.full.xml inv.xml
          rm inv.xml
          # make sure no unintended changes are done to the xml
          ${rnv}/bin/rnv -q ${all} $out/fragment.full.xml
          runHook postCheck
        '';
    } // removeAttrs args [ "meta" ]);

  mkDerivationStage2 = lib.makeOverridable ({ src, dname ? src.dname, schemas ? src.schemas, meta ? { }, xsltInputs ? [ ], ... } @args:
    let
      xsltInputs' = [
        ./prep2/3_jira_addon.xslt
      ] ++ xsltInputs;
    in
    stdenvNoCC.mkDerivation ((common "prep2" src dname) // {
      inherit schemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      xsltInputs = xsltInputs';
      buildPhase = ''
        runHook preBuild
        cp ${pipeline.includeXslt xsltInputs'} project.xslt
        # performs pre-calculations (datastructure) for better processing
        saxon ${src}/fragment.full.xml 1_parse-url.xslt 2_self-path.xslt 3_resolve-urls.xslt \
        | c14n > $out/fragment.full.xml
        runHook postBuild
      '';
      checkPhase = ''
        runHook preCheck
        saxon $out/fragment.full.xml inv.xslt \
        | c14n > inv.xml
        xml-diff ${src}/fragment.full.xml inv.xml
        rm inv.xml
        runHook postCheck
      '';
    } // removeAttrs args [ "meta" "xsltInputs" ]));

  mkDerivationStage3 = lib.makeOverridable ({ src, dname ? src.dname, schemas ? src.schemas, meta ? { }, xsltInputs ? [ ], ... } @args:
    stdenvNoCC.mkDerivation ((common "prep3" src dname) // {
      inherit schemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      buildPhase = ''
        runHook preBuild
        cp ${pipeline.includeXslt xsltInputs} project.xslt
        # adds annotations
        saxon ${src}/fragment.full.xml 1_check.xslt \
        | c14n > $out/fragment.full.xml
        runHook postBuild
      '';
      checkPhase = ''
        runHook preCheck
        # TODO: implement
        saxon $out/fragment.full.xml inv.xslt \
        | c14n > inv.xml
        xml-diff ${src}/fragment.full.xml inv.xml
        rm inv.xml
        runHook postCheck
      '';
    } // removeAttrs args [ "meta" ]));

  # "Stage 4" will extend the fragment.full.xml with export relevant data, that shall be common between different exporters
  mkDerivationStage4 = lib.makeOverridable ({ src, dname ? src.dname, schemas ? src.schemas, meta ? { }, xsltInputs ? [ ], xsltInputsInvers ? [ ], ... } @args:
    stdenvNoCC.mkDerivation ((common "prep4" src dname) // {
      inherit schemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      buildPhase = ''
        runHook preBuild
        cp ${pipeline.includeXslt xsltInputs} project.xslt
        # adds annotations
        saxon ${src}/fragment.full.xml 1_index.xslt 2_placeholder.xslt 8_mk-label.xslt 9_markdown.xslt \
        | c14n > $out/fragment.full.xml
        runHook postBuild
      '';
      checkPhase = ''
        runHook preCheck
        cp ${pipeline.includeXslt xsltInputsInvers} project_inv.xslt
        # TODO: implement
        saxon $out/fragment.full.xml inv.xslt \
        | c14n > inv.xml
        xml-diff ${src}/fragment.full.xml inv.xml
        rm inv.xml
        runHook postCheck
      '';
    } // removeAttrs args [ "meta" ]));

  # dd:urn:uuid:02851141-6258-4c14-b990-14bf62a8089a?rel=implement
  mkDerivationDeploy1 = { src, urns, dname ? src.dname, schemas ? src.schemas, meta ? { }, ... } @args:
    stdenvNoCC.mkDerivation ((common "deploy1" src dname) // {
      inherit schemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      buildPhase = ''
        runHook preBuild
        saxon ${src}/fragment.full.xml 1_dereference.xslt 2_filter-view.xslt 3_unpack-ref.xslt > 1.xml
        ${libxslt}/bin/xsltproc --stringparam urn "${urns}" select-fragment.xslt 1.xml \
        | c14n > $out/fragment.full.xml
        runHook postBuild
      '';
      checkPhase = ''
        runHook preCheck
        saxon $out/fragment.full.xml check-deref.xslt
        runHook postCheck
      '';
    } // removeAttrs args [ "meta" ]);

  # dd:urn:uuid:02851141-6258-4c14-b990-14bf62a8089a?rel=implement
  mkDerivationDeploy2 = { src, urn, dname ? src.dname, schemas ? src.schemas, meta ? { }, ... } @args:
    stdenvNoCC.mkDerivation ((common "deploy2" src dname) // {
      inherit schemas;
      meta = lib.recursiveUpdate
        {
          schedulingPriority = src.meta.schedulingPriority - 1;
        }
        meta;
      buildPhase = ''
        runHook preBuild
        ${libxslt}/bin/xsltproc --stringparam urn ${urn} select-fragment.xslt ${src}/fragment.full.xml > 1.xml
        if ! c14n < 1.xml > $out/fragment.full.xml; then
          echo "error: failed to select: ${urn}"
          echo "       This is usually the case, when the deploy collection contains the urn not at all or more than once."
          exit 1
        fi
        runHook postBuild
      '';
      checkPhase = ''
        runHook preCheck
        saxon $out/fragment.full.xml check-uniqueID.xslt
        runHook postCheck
      '';
    } // removeAttrs args [ "meta" ]);
}
