{ runCommand
, json2ics
, jqWrapper
, jq
, jqPkgs
, makeWrapper
, lib
, saxon
, csf2x
, xml2json
, json2lua
, tree2dir
}:
let
  convertXml2Json = xmlFile: runCommand "out.json" { } ''
    ${xml2json}/bin/xml2json < ${xmlFile} > "$out"
  '';
  genMakeFn = fnName: script: src:
    runCommand "dd-${fnName}-${src.dname}"
      {
        meta.schedulingPriority = src.meta.schedulingPriority - 1;
      }
      (script "${src}/fragment.full.xml");
  jqDd = jqWrapper.override { plugins = with jqPkgs; [ docdir url xml ]; };
in
(lib.mapAttrs (n: v: genMakeFn n v) {
  DDLinks = src: ''
    # urn:uuid:47e54d51-7d0c-4187-8f7e-1cdcf41f1d40
    mkdir -p $out/nix-support
    ${jqDd}/bin/jq -r -f "${./DDLinks.jq}" ${convertXml2Json src} \
    > $out/DDLinks.csv
    echo "doc DDLinks $out/DDLinks.csv" > $out/nix-support/hydra-build-products
  '';
  list = src: ''
    # dd:urn:uuid:918bc091-2da7-4719-bbb5-1f2ef845e664?rel=implement
    mkdir -p $out/nix-support
    ${saxon}/bin/saxon -warnings:fatal ${src} ${./list.xslt} \
    | ${xml2json}/bin/xml2json \
    | ${jqDd}/bin/jq -f ${./list.jq} - \
    | ${csf2x}/bin/csf2x $out/out.csv $out/out.xlsx
    echo "doc csv $out/out.csv" > $out/nix-support/hydra-build-products
    echo "doc xlsx $out/out.xlsx" >> $out/nix-support/hydra-build-products
  '';
  log-annotations = src: ''
    # dd:urn:uuid:a6e8fc8e-6f72-46eb-8d9f-b5465233fa03
    mkdir -p $out/nix-support
    ${saxon}/bin/saxon -warnings:fatal ${src} ${./log-annotations.xslt} \
    | ${xml2json}/bin/xml2json \
    | ${jqDd}/bin/jq -f ${./log-annotations.jq} - \
    | ${csf2x}/bin/csf2x $out/out.csv $out/out.xlsx
    echo "doc csv $out/out.csv" > $out/nix-support/hydra-build-products
    echo "doc xlsx $out/out.xlsx" >> $out/nix-support/hydra-build-products
  '';
  todos = src: ''
    mkdir -p $out/nix-support
    ${saxon}/bin/saxon -warnings:fatal ${src} ${./todo.xslt} \
    | ${xml2json}/bin/xml2json \
    | ${jq}/bin/jq '.todos.todo | { "todos": [ (first | keys_unsorted), (.[] | [.[]]) ] }' - \
    | ${csf2x}/bin/csf2x $out/out.csv $out/out.xlsx
    echo "doc csv $out/out.csv" > $out/nix-support/hydra-build-products
    echo "doc xlsx $out/out.xlsx" >> $out/nix-support/hydra-build-products
  '';
  code-insights = src: ''
    mkdir -p $out/nix-support
    cd $out/nix-support
    ${saxon}/bin/saxon -warnings:fatal ${src} ${./code-insights.xslt} \
    | ${xml2json}/bin/xml2json \
    | ${jq}/bin/jq -f ${./code-insights.jq} \
    | ${tree2dir}/bin/tree2dir
  '';
  gexf = src: ''
    mkdir -p "$out/nix-support"
    ${saxon}/bin/saxon -warnings:fatal "${src}" "${./gexf.xslt}" > "$out/out.gexf"
    echo "doc out $out/out.gexf" > "$out/nix-support/hydra-build-products"
  '';
  glossary = src: ''
    # dd:urn:uuid:b4c8b510-f122-4ec2-b4b6-6404ac31fa83?rel=implement
    mkdir -p $out/nix-support
    ${saxon}/bin/saxon -warnings:fatal ${src} ${./glossary.xslt} \
    | ${xml2json}/bin/xml2json \
    | ${jqDd}/bin/jq -f ${./glossary.jq} - \
    | ${csf2x}/bin/csf2x $out/out.csv $out/out.xlsx
    echo "doc csv $out/out.csv" > $out/nix-support/hydra-build-products
    echo "doc xlsx $out/out.xlsx" >> $out/nix-support/hydra-build-products
  '';
}) // {
  ext-links = src: runCommand "dd-ext-links-${src.dname}"
    {
      nativeBuildInputs = [ saxon xml2json jqDd ];
    } ''
    # dd:urn:uuid:d8cd234f-ffa4-4bbe-a0ef-9cb35d2f97f7
    mkdir -p $out/nix-support
    saxon -warnings:fatal ${src}/fragment.full.xml ${./ext-links.xslt} \
    | xml2json \
    | jq --arg dname ${src.dname} -f ${./ext-links.jq} - \
    > $out/out.json
    echo "doc out $out/out.json" > $out/nix-support/hydra-build-products
  '';

  summary = src: runCommand "dd-summary-${src.dname}"
    {
      nativeBuildInputs = [ saxon xml2json jq json2lua ];
    } ''
    mkdir -p $out/nix-support
    saxon -warnings:fatal ${src}/fragment.full.xml ${./summary.xslt} \
    | xml2json \
    | jq --compact-output '.summaries.summary' \
    | tee $out/out.json \
    | json2lua > $out/out.lua
    echo "doc json $out/out.json" > $out/nix-support/hydra-build-products
    echo "doc lua $out/out.lua" >> $out/nix-support/hydra-build-products
  '';

  code-insights-schemas = [ ./code-insights.meta.annotation.rnc ];
}
