{ lib, pipeline, plugin, runCommandLocal, import-jira, import-doors, json2rnc, compile-workdir, external-objects, jq }:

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
  documentKeys = [ "name" "src" "outputs" "schemas" "deps" "transforms" ] ++ lib.attrNames templateKeys;
  topKeys = [ "document" "documents" "schemas" "cache" "jira" "doors" "external-objects" "plugins" "transforms" ] ++ lib.attrNames templateKeys;
  pluginKeys = [ "name" "path" "command" "after" ];
  cacheKeys = [ "dir" "mode" ];
  externalObjectsKeys = [ "enabled" "dir" ];
  cacheModes = [ "offline" "refresh-missing" "refresh" ];
  sourceKeys = {
    jira = [ "name" "url" "jql" "dir" "outputs" ];
    doors = [ "name" "dir" "outputs" ];
  };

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

  # a plugin has a table for its options like a stage has for its templates
  cfg = checkKeys "the top level" (topKeys ++ lib.attrNames plugins) config;

  # [[plugins]]: name -> { name, path, command, after }, see doc/DD/85_Cnfg/10_Plgn
  plugins =
    let
      entries = config.plugins or [ ];
      reserved = lib.unique (topKeys ++ documentKeys ++ knownOutputs ++ baseStages
        ++ [ "stages" "dname" "collectionWorkdir" "collectionStore" ]);
      check = i: p:
        let
          p' = checkKeys "[[plugins]] number ${toString i}" pluginKeys p;
          name = p'.name or (fail "[[plugins]] number ${toString i} needs name");
          command = checkList "[[plugins]] ${name}: command" (p'.command or (fail "[[plugins]] ${name} needs command"));
          after = p'.after or "prep4";
        in
        if !builtins.isString name || builtins.match "[A-Za-z][A-Za-z0-9_-]*" name == null then
          fail "[[plugins]] number ${toString i}: name has to consist of letters, digits, - and _ and start with a letter"
        else if lib.elem name reserved then fail "[[plugins]] ${name}: the name is used by DocDir"
        else if command == [ ] then fail "[[plugins]] ${name}: command is empty"
        else if !lib.elem after plugin.interfaceStages then
          fail "[[plugins]] ${name}: after has to be one of ${lib.concatStringsSep ", " plugin.interfaceStages}"
        else {
          inherit name command after;
          path = pluginDir "[[plugins]] ${name}: path" (p'.path or (fail "[[plugins]] ${name} needs path"));
        };
      list = lib.imap1 check entries;
      names = map (p: p.name) list;
      twice = lib.unique (lib.filter (n: lib.count (m: m == n) names > 1) names);
    in
    if !builtins.isList entries then fail "plugins has to be a list, use [[plugins]]"
    else if twice != [ ] then fail "plugin ${lib.concatStringsSep ", " twice} is defined twice"
    else lib.listToAttrs (map (p: lib.nameValuePair p.name p) list);

  # the directory of a plugin, changes of its Git data do not cause a rebuild
  pluginDir = where: p:
    let
      path = root + "/${p}";
    in
    if lib.hasPrefix "/" p then fail "${where}: ${p} has to be relative to the configuration"
    else if !builtins.pathExists path then fail "${where}: ${p} does not exist"
    else if builtins.readFileType path != "directory" then fail "${where}: ${p} has to be a directory"
    else
      builtins.path {
        inherit path;
        name = lib.strings.sanitizeDerivationName "docdir-plugin-${baseNameOf path}";
        filter = f: type: baseNameOf f != ".git";
      };

  # options of a plugin: the document's options replace the options of the top level
  pluginOptions = name: d: plugin:
    let
      table = where: value:
        if builtins.isAttrs value then value else fail "${where} has to be a table with the options of the plugin";
    in
    table "[${plugin}]" (cfg.${plugin} or { }) // table "${name}.${plugin}" (d.${plugin} or { });

  # the plugins used as step of the pipeline, in the given order
  checkTransforms = name: outputs: transforms:
    let
      list = checkList "${name}.transforms" transforms;
      unknown = lib.subtractLists (lib.attrNames plugins) list;
      both = lib.intersectLists list outputs;
    in
    if unknown != [ ] then fail "${name}.transforms: no plugin ${lib.concatStringsSep ", " unknown}, add it to [[plugins]]"
    else if lib.unique list != list then fail "${name}.transforms contains a plugin twice"
    else if both != [ ] then fail "${name}: plugin ${lib.concatStringsSep ", " both} is used in transforms and outputs"
    else list;

  # adds the plugins used by a document to the stages
  # A plugin of transforms replaces the output of its stage for all following stages and plugins.
  pluginOverlay = name: d: outputs: transforms: old:
    let
      transformsAfter = stage: lib.filter (t: plugins.${t}.after == stage) transforms;
      mkStage = transform: p: lib.nameValuePair p (
        let
          inherit (plugins.${p}) after path command;
        in
        pipeline.compileStage after (if transform then after else p) (src: plugin.mkDerivation {
          inherit src path command transform;
          stage = after;
          name = p;
          options = pluginOptions name d p;
        })
      );
    in
    old
    // lib.listToAttrs (map (mkStage true) transforms)
    // lib.listToAttrs (map (mkStage false) (lib.filter (o: plugins ? ${o}) outputs))
    // { stages = lib.concatMap (stage: [ stage ] ++ transformsAfter stage) old.stages; };

  # downloaded data, see doc/DD/85_Cnfg/20_Cache
  cache =
    let
      c = checkKeys "[cache]" cacheKeys (cfg.cache or { });
    in
    {
      dir = c.dir or "docdir-cache";
      mode =
        if lib.elem (c.mode or "offline") cacheModes then c.mode or "offline"
        else fail "cache.mode has to be one of ${lib.concatStringsSep ", " cacheModes}";
    };

  # [[jira]] and [[doors]]: name -> { type, dir, ... }
  sources =
    let
      names = map (s: s.name) sourceList;
      twice = lib.unique (lib.filter (n: lib.count (m: m == n) names > 1) names);
    in
    if twice == [ ] then lib.listToAttrs (map (s: lib.nameValuePair s.name s) sourceList)
    else fail "source ${lib.concatStringsSep ", " twice} is defined twice";
  sourceList = lib.concatMap
    (type:
      let
        entries = cfg.${type} or [ ];
      in
      if !builtins.isList entries then fail "${type} has to be a list, use [[${type}]]"
      else
        lib.imap1
          (i: s:
            let
              s' = checkKeys "[[${type}]] number ${toString i}" sourceKeys.${type} s;
              name = s'.name or (fail "[[${type}]] number ${toString i} needs name");
              required = k: s'.${k} or (fail "[[${type}]] ${name} needs ${k}");
            in
            s' // {
              inherit type name;
              # relative to the configuration
              dir = s'.dir or "${cache.dir}/${type}/${name}";
            } // lib.optionalAttrs (type == "jira") {
              url = required "url";
              jql = required "jql";
            })
          entries)
    [ "jira" "doors" ];

  # the cache entry of a source without the files written by docdir gather,
  # a new download with the same content does not cause a rebuild
  cacheEntry = s:
    let
      path = root + "/${s.dir}";
      hint = {
        jira = "fill it with `docdir gather jira ${s.name}` or set cache.mode to refresh-missing";
        doors = "provide the DOORS export of the module there";
      }.${s.type};
    in
    if lib.hasPrefix "/" s.dir then fail "${s.name}.dir: ${s.dir} has to be relative to the configuration"
    else if !builtins.pathExists path then fail "cache entry ${s.dir} of ${s.type} ${s.name} is missing, ${hint}"
    else
      builtins.path {
        inherit path;
        name = "docdir-cache-${s.type}-${s.name}";
        filter = p: type: !(lib.elem (baseNameOf p) [ "manifest.json" "inputs.json" ]);
      };

  importSource = s:
    let
      entry = cacheEntry s;
    in
    {
      jira = import-jira.mkDerivation {
        dname = s.name;
        inherit (s) jql;
        jiraurl = s.url;
        srcs = map (f: "${entry}/${f}") (lib.attrNames (lib.filterAttrs
          (f: type: type == "regular" && lib.hasSuffix ".json" f)
          (builtins.readDir entry)));
      };
      doors = import-doors.mkDerivation {
        dname = s.name;
        src = entry;
        # the module meta data uses kdm, which is declared by the document otherwise
        postInstall = ''
          if [ ! -e "$out"/default.xml.attrs.do ]; then
            echo "echo 'xmlns:kdm=\"http://docdir.esg-gmbh.de/kdm\"'" > "$out"/default.xml.attrs.do
          fi
        '';
      };
    }.${s.type};

  # external objects: <dir>/<document>.json as written by nix-prefetch-urls, the files in <dir>/objects/<sha256>
  externalObjects =
    let
      e = checkKeys "[external-objects]" externalObjectsKeys (cfg.external-objects or { });
      dir = e.dir or "${cache.dir}/external-objects";
    in
    {
      enabled =
        if builtins.isBool (e.enabled or false) then e.enabled or false
        else fail "external-objects.enabled has to be true or false";
      inherit dir;
      path = root + "/${dir}";
    };

  # the external objects of a document or source in the cache
  externalObjectsEntries = name:
    let
      jsonFile = externalObjects.path + "/${name}.json";
    in
    lib.optionals (builtins.pathExists jsonFile) (lib.importJSON jsonFile);

  # the external objects in the catalogs of the dependencies, documents use them from there
  externalObjectsOfDeps = name:
    let
      deps = documents.${name}.deps or [ ];
    in
    lib.unique (lib.concatMap (n: map (o: o.name) (externalObjectsEntries n) ++ externalObjectsOfDeps n) deps);

  # the catalog of the external objects of a document, added to the document like a dependency
  externalObjectsCatalog = name:
    let
      inherit (externalObjects) dir path;
      ofDeps = externalObjectsOfDeps name;
      entries = builtins.filter (o: !builtins.elem o.name ofDeps) (externalObjectsEntries name);
      # the files of the cache, with the same store path as requireFile would expect
      object = o:
        let
          file = path + "/objects/${o.sha256}";
        in
        if builtins.pathExists file then
          builtins.path { path = file; name = "noname"; inherit (o) sha256; recursive = false; }
        else fail "external object ${o.url} of ${name} is missing in ${dir}/objects, run `docdir gather external-objects`";
      catalog = external-objects.import-external-objects {
        src = path;
        filterDname = name;
        urn = "docdir.toml:${name}";
        inherit entries;
        objects = lib.listToAttrs (map (o: lib.nameValuePair o.sha256 (object o))
          (builtins.filter (o: o ? sha256) entries));
      };
    in
    lib.optional (entries != [ ]) {
      mergedStore = compile-workdir.mkDerivation {
        dname = "${name}-external-objects";
        src = catalog;
      };
    };

  # variant: externalObjects adds the catalogs, extraOutputs are built in addition
  collectionOverlay = variant: name: deps:
    let
      all = deps ++ lib.optionals variant.externalObjects (externalObjectsCatalog name);
    in
    lib.optional (all != [ ]) (pipeline.collectionOverlay all);

  # sources to download, used by docdir gather
  gatherPlan = lib.mapAttrsToList
    (name: s: { inherit (s) type name url jql; dir = toString (root + "/${s.dir}"); })
    (lib.filterAttrs (n: s: s.type == "jira") sources);

  documents =
    let
      single = lib.optionalAttrs (cfg ? document) (
        let
          d = checkKeys "[document]" (documentKeys ++ lib.attrNames plugins) cfg.document;
          name = d.name or (if d ? src then baseNameOf d.src else fail "[document] needs src");
        in
        { ${name} = d; }
      );
      several = lib.mapAttrs
        (name: d: checkKeys "[documents.${name}]" (documentKeys ++ lib.attrNames plugins) d)
        (cfg.documents or { });
      both = builtins.intersectAttrs single several;
      bothSources = builtins.intersectAttrs sources (single // several);
    in
    if both != { } then fail "document ${lib.concatStringsSep ", " (lib.attrNames both)} is defined twice"
    else if bothSources != { } then fail "${lib.concatStringsSep ", " (lib.attrNames bothSources)} is defined as document and as source"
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

  checkOutputs = name: outputs:
    let
      unknownOutputs = lib.subtractLists (knownOutputs ++ lib.attrNames plugins) (checkList "${name}.outputs" outputs);
    in
    if unknownOutputs == [ ] then outputs
    else fail "${name}.outputs: unknown output ${lib.concatStringsSep ", " unknownOutputs}, known: ${lib.concatStringsSep ", " (knownOutputs ++ lib.attrNames plugins)}";

  # a source is a document without templates, by default only its store is built for other documents
  mkSource = variant: name: s:
    let
      outputs = checkOutputs name (s.outputs or [ ]);
    in
    pipeline.env {
      dname = name;
      src = importSource s;
      schemas = lib.optional (s.type == "jira") (json2rnc "jira" import-jira.ddMetaJson);
      pipelineOverlays = [
        (old: old // { stages = baseStages ++ lib.unique (outputs ++ variant.extraOutputs); })
        (pluginOverlay name { } outputs [ ])
      ] ++ collectionOverlay variant name [ ];
      passthru = { configOutputs = outputs; configTransforms = [ ]; };
    };

  mkDocument = variant: envs: name: d:
    let
      outputs = checkOutputs name (d.outputs or [ "pdf" "html" ]);
      transforms = checkTransforms name outputs (d.transforms or cfg.transforms or [ ]);
      deps = map
        (n: envs.${n} or (fail "${name}.deps: no document or source ${n}"))
        (checkList "${name}.deps" (d.deps or [ ]));
    in
    pipeline.env {
      dname = name;
      src = file "${name}.src" (d.src or (fail "${name} needs src"));
      schemas = files "schemas" (cfg.schemas or [ ]) ++ files "${name}.schemas" (d.schemas or [ ]);
      pipelineOverlays = [
        (old: old // { stages = baseStages ++ lib.unique (outputs ++ variant.extraOutputs); })
        (pluginOverlay name d outputs transforms)
      ] ++ collectionOverlay variant name deps ++ [
        (old: old
          // pdfOverlay name d old
          // xsltOverlay name d "html" old
          // xsltOverlay name d "html-one" old
          // xsltOverlay name d "prep2" old
          // xsltOverlay name d "prep3" old
          // xsltOverlay name d "prep4" old)
      ];
      passthru = { configOutputs = outputs; configTransforms = transforms; };
    };

  mkEnvs = variant:
    let
      envs = lib.mapAttrs (mkDocument variant envs) documents // lib.mapAttrs (mkSource variant) sources;
    in
    envs;

  # cache.mode is used by docdir build only, but checked for every build
  envs = builtins.seq cache.mode (mkEnvs { externalObjects = externalObjects.enabled; extraOutputs = [ ]; });

  # the external objects referenced by all documents, without the catalogs, used by docdir gather
  extLinks = runCommandLocal "docdir-ext-links" { nativeBuildInputs = [ jq ]; } ''
    jq -s add ${lib.concatMapStringsSep " " (env: "${env.ext-links}/out.json")
      (lib.attrValues (mkEnvs { externalObjects = false; extraOutputs = [ "ext-links" ]; }))} > "$out"
  '';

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

  # the input of a plugin with the given stage in after: <document>/ with its schema in <document>/schema/
  # for the development of plugins, used by docdir interface
  interfaces = lib.genAttrs plugin.interfaceStages (stage:
    runCommandLocal "docdir-interface" { } (''
      mkdir "$out"
    '' + lib.concatStrings (lib.mapAttrsToList
      (name: _:
        let
          env = envs.${name};
          # as for outputs, after the plugins of transforms
          src = env.${lib.last ([ stage ] ++ lib.filter (t: plugins.${t}.after == stage) env.configTransforms)};
        in
        ''
          mkdir "$out"/${lib.escapeShellArg name}
          cp -r --dereference --no-preserve=mode ${src}/fragment.full.xml ${src}/objects "$out"/${lib.escapeShellArg name}/
          cp -r --no-preserve=mode ${plugin.interface stage src.schemas} "$out"/${lib.escapeShellArg name}/schema
        '')
      documents)));
in
{
  documents = envs;
  inherit dist cache gatherPlan extLinks knownOutputs interfaces;
  externalObjects = { inherit (externalObjects) enabled; dir = toString externalObjects.path; };
}
