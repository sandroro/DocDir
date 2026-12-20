{ lib, pipeline, runCommandLocal }:

# Documents described by a docdir.toml, see doc/DD/85_Cnfg
#
# root: directory the paths of the configuration are relative to
# config: parsed configuration, defaults to <root>/docdir.toml
{ root
, config ? builtins.fromTOML (builtins.readFile (root + "/docdir.toml"))
}:
let
  # stages up to prep4, the outputs are added per document
  baseStages = [ "store" "mergedStore" "full" "prep1" "prep2" "prep3" "prep4" ];
  knownOutputs = [ "pdf" "html" "html-one" "metric" "ext-links" "summary" "code-insights" "DDLinks" "list" "log-annotations" "todos" "gexf" "glossary" ];

  # templates per stage, valid in the top level (all documents) and per document
  templateKeys = {
    pdf = [ "tex" "xslt" "identifierRegister" ];
    html = [ "xslt" ];
    html-one = [ "xslt" ];
    prep2 = [ "xslt" ];
    prep3 = [ "xslt" ];
    prep4 = [ "xslt" ];
  };
  documentKeys = [ "name" "src" "outputs" "schemas" "deps" ] ++ lib.attrNames templateKeys;
  topKeys = [ "document" "documents" "schemas" ] ++ lib.attrNames templateKeys;

  fail = msg: throw "docdir.toml: ${msg}";

  checkKeys = where: allowed: attrs:
    let
      unknown = lib.subtractLists allowed (lib.attrNames attrs);
    in
    if unknown == [ ] then attrs
    else fail "unknown key ${lib.concatStringsSep ", " unknown} in ${where}, allowed: ${lib.concatStringsSep ", " allowed}";

  checkList = where: value:
    if builtins.isList value && lib.all builtins.isString value then value
    else fail "${where} has to be a list of strings";

  # a path of the configuration, copied to the store on its own,
  # changes of other files of the root do not cause a rebuild
  file = where: p:
    let
      path = root + "/${p}";
    in
    if lib.hasPrefix "/" p then fail "${where}: ${p} has to be relative to the configuration"
    else if !builtins.pathExists path then fail "${where}: ${p} does not exist"
    else builtins.path { inherit path; name = lib.strings.sanitizeDerivationName (baseNameOf p); };
  files = where: ps: map (file where) (checkList where ps);

  cfg = checkKeys "the top level" topKeys config;

  documents =
    let
      single = lib.optionalAttrs (cfg ? document) (
        let
          d = checkKeys "[document]" documentKeys cfg.document;
          name = d.name or (if d ? src then baseNameOf d.src else fail "[document] needs src");
        in
        { ${name} = d; }
      );
      several = lib.mapAttrs
        (name: d: checkKeys "[documents.${name}]" documentKeys d)
        (cfg.documents or { });
      both = builtins.intersectAttrs single several;
    in
    if both != { } then fail "document ${lib.concatStringsSep ", " (lib.attrNames both)} is defined twice"
    else if single == { } && several == { } then fail "no document defined, add [document] or [documents.<name>]"
    else single // several;

  # stage templates: the document's settings replace the top level settings
  templates = name: d: stage:
    let
      where = if cfg ? documents && cfg.documents ? ${name} then "[documents.${name}.${stage}]" else "[${stage}]";
    in
    checkKeys where templateKeys.${stage} ((cfg.${stage} or { }) // (d.${stage} or { }));

  xsltOverlay = name: d: stage: old:
    let
      t = templates name d stage;
    in
    lib.optionalAttrs (t ? xslt) {
      ${stage} = pipeline.overrideStage old.${stage} { xsltInputs = files "${stage}.xslt" t.xslt; };
    };

  pdfOverlay = name: d: old:
    let
      t = templates name d "pdf";
    in
    {
      pdf = pipeline.overrideStage old.pdf ({ }
        // lib.optionalAttrs (t ? tex) { texInputs = files "pdf.tex" t.tex; }
        // lib.optionalAttrs (t ? xslt) { xsltInputs = files "pdf.xslt" t.xslt; }
        // lib.optionalAttrs (t ? identifierRegister) {
        withIdentifierRegister =
          if builtins.isBool t.identifierRegister then t.identifierRegister
          else fail "pdf.identifierRegister has to be true or false";
      });
    };

  mkDocument = name: d:
    let
      outputs = checkList "${name}.outputs" (d.outputs or [ "pdf" "html" ]);
      unknownOutputs = lib.subtractLists knownOutputs outputs;
      deps = map
        (n: envs.${n} or (fail "${name}.deps: no document ${n}"))
        (checkList "${name}.deps" (d.deps or [ ]));
    in
    if unknownOutputs != [ ] then fail "${name}.outputs: unknown output ${lib.concatStringsSep ", " unknownOutputs}, known: ${lib.concatStringsSep ", " knownOutputs}"
    else
      pipeline.env {
        dname = name;
        src = file "${name}.src" (d.src or (fail "${name} needs src"));
        schemas = files "schemas" (cfg.schemas or [ ]) ++ files "${name}.schemas" (d.schemas or [ ]);
        pipelineOverlays = [
          (old: old // { stages = baseStages ++ outputs; })
        ] ++ lib.optional (deps != [ ]) (pipeline.collectionOverlay deps) ++ [
          (old: old
            // pdfOverlay name d old
            // xsltOverlay name d "html" old
            // xsltOverlay name d "html-one" old
            // xsltOverlay name d "prep2" old
            // xsltOverlay name d "prep3" old
            // xsltOverlay name d "prep4" old)
        ];
        passthru.configOutputs = outputs;
      };

  envs = lib.mapAttrs mkDocument documents;

  # the outputs of all documents: <document>/<output>/
  dist = runCommandLocal "docdir-dist" { } (''
    mkdir "$out"
  '' + lib.concatStrings (lib.mapAttrsToList
    (name: env: lib.concatMapStrings
      (output: ''
        mkdir -p "$out"/${lib.escapeShellArg name}
        cp -r --dereference --no-preserve=mode ${env.${output}} "$out"/${lib.escapeShellArg "${name}/${output}"}
        rm -rf "$out"/${lib.escapeShellArg "${name}/${output}"}/nix-support
      '')
      env.configOutputs)
    envs));
in
{
  documents = envs;
  inherit dist;
}
