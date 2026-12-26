{ pkgs, docdirCli }:
let
  inherit (pkgs) lib docdir runCommandLocal callPackage;

  golden = callPackage ./golden.nix { };

  libTests = import ../lib/tests.nix { inherit lib; };

  # Documents of doc/examples, compared stage by stage.
  # examples.collection references the other examples (cross-document references).
  docTest = attr:
    let
      doc = lib.getAttrFromPath attr docdir.doc;
    in
    golden.mkTest {
      name = lib.concatStringsSep "-" attr;
      collect = ''
        ${golden.xml "${doc.full}/fragment.full.xml" "full.xml"}
        ${golden.xml "${doc.prep4}/fragment.full.xml" "prep4.xml"}
        ${golden.html doc.html "html"}
        ${golden.pdf doc.pdf "pdf"}
      '';
    };

  docTests = map docTest [
    [ "examples" "German" ]
    [ "examples" "PDFTmpl" ]
    [ "examples" "WorkingDir" ]
    [ "examples" "collection" ]
  ];

  # Jira: raw data as written by gather-jira, see tests/fixtures/jira
  jiraWorkdir = docdir.import-jira.mkDerivation {
    dname = "jira-fixture";
    jql = "project in (DEMO, TOOL)";
    jiraurl = "https://jira.example.com";
    srcs = map (f: ./fixtures/jira + "/${f}")
      (builtins.attrNames (builtins.readDir ./fixtures/jira));
  };
  jiraStore = docdir.compile-workdir.mkDerivation {
    dname = "jira-fixture";
    src = jiraWorkdir;
  };

  # DOORS: raw data of one module as written by gather-doors, see tests/fixtures/doors
  doorsWorkdir = docdir.import-doors.mkDerivation {
    dname = "doors-fixture";
    src = ./fixtures/doors/00013b04;
  };
  doorsStore = docdir.compile-workdir.mkDerivation {
    dname = "doors-fixture";
    src = doorsWorkdir;
  };

  importTests = [
    (golden.mkTest {
      name = "import-jira";
      collect = ''
        ${golden.tree jiraWorkdir "workdir"}
        ${golden.tree jiraStore.dir "store"}
      '';
    })
    (golden.mkTest {
      name = "import-doors";
      collect = ''
        ${golden.tree doorsWorkdir "workdir"}
        ${golden.tree doorsStore.dir "store"}
      '';
    })
  ];

  goldenTests = docTests ++ importTests;

  # docdir.toml: two documents, a template for all and a collection, see tests/fixtures/config
  configRoot = ./fixtures/config;
  configBase = builtins.fromTOML (builtins.readFile (configRoot + "/docdir.toml"));
  fromConfig = config: docdir.fromConfig { root = configRoot; inherit config; };
  configured = fromConfig configBase;
  spec = configBase.documents.Spec;
  jira = builtins.head configBase.jira;
  doors = builtins.head configBase.doors;

  site = builtins.head configBase.plugins;
  # the plugin site with changes
  withSite = changes: configBase // { plugins = [ (site // changes) ] ++ builtins.tail configBase.plugins; };

  # the output of the stages matches the interface of plugins
  # DD and the golden examples use most features, Spec and Index the plugins, Jira and DOORS
  interfaceTest =
    let
      check = env: stage: ''
        echo "${env.${stage}.name}"
        rnv -q ${docdir.plugin.interface stage env.${stage}.schemas}/interface.rnc ${env.${stage}}/fragment.full.xml
      '';
      envs = [ docdir.doc.DD docdir.doc.examples.collection docdir.doc.examples.WorkingDir configured.documents.Spec configured.documents.Index ];
      # an element without namespace in a text
      invalidNotice = pkgs.testers.testBuildFailure (fromConfig (configBase // {
        documents.Spec = spec // { notice = { text = "invalid"; element = "b"; }; };
      })).documents.Spec.notice;
    in
    runCommandLocal "docdir-plugin-interface-test" { nativeBuildInputs = with pkgs; [ rnv jing-trang libxml2 ]; } ''
      ${lib.concatMapStrings (env: lib.concatMapStrings (check env) docdir.plugin.interfaceStages) envs}
      # the schema as one file is the same schema
      schema=${docdir.plugin.interface "prep4" configured.documents.Spec.prep4.schemas}
      jing "$schema/interface.rng" ${configured.documents.Spec.prep4}/fragment.full.xml
      # relations are not parsed in prep1 and not numbered in prep3
      for f in ${configured.documents.Spec.prep1} ${configured.documents.Spec.prep3}; do
        if rnv -q "$schema/interface.rnc" "$f/fragment.full.xml" 2> /dev/null; then
          echo "$f matches the schema of prep4" >&2
          exit 1
        fi
      done
      # an invalid output of a plugin in transforms stops the build
      grep -q 'the output of the plugin notice does not match the schema of the stage prep1' ${invalidNotice}/testBuildFailure.log
      touch "$out"
    '';

  # each has to fail with a message
  invalidConfigs = {
    unknown-top-level-key = configBase // { foo = 1; };
    unknown-document-key = configBase // { documents.Spec = spec // { foo = 1; }; };
    unknown-template-key = configBase // { pdf.foo = 1; };
    unknown-output = configBase // { documents.Spec = spec // { outputs = [ "docx" ]; }; };
    outputs-no-list = configBase // { documents.Spec = spec // { outputs = "pdf"; }; };
    missing-src = configBase // { documents.Spec = spec // { src = "docs/Missing"; }; };
    absolute-src = configBase // { documents.Spec = spec // { src = "/etc"; }; };
    no-src = configBase // { documents.Spec = removeAttrs spec [ "src" ]; };
    missing-template = configBase // { pdf.tex = [ "templates/missing.tex" ]; };
    unknown-dep = configBase // { documents.Spec = spec // { deps = [ "Missing" ]; }; };
    identifier-register-no-bool = configBase // { documents.Spec = spec // { pdf.identifierRegister = "yes"; }; };
    no-document = removeAttrs configBase [ "documents" ];
    defined-twice = configBase // { document = spec // { name = "Spec"; }; };
    unknown-cache-key = configBase // { cache.foo = 1; };
    unknown-cache-mode = configBase // { cache.mode = "online"; };
    unknown-source-key = configBase // { jira = [ (jira // { foo = 1; }) ]; };
    source-no-name = configBase // { jira = [ (removeAttrs jira [ "name" ]) ]; };
    jira-no-jql = configBase // { jira = [ (removeAttrs jira [ "jql" ]) ]; };
    source-no-list = configBase // { doors = doors; };
    missing-cache-entry = configBase // { cache.dir = "missing-cache"; };
    source-and-document = configBase // { jira = [ (jira // { name = "Spec"; }) ]; };
    source-twice = configBase // { doors = [ (doors // { name = "Issues"; }) ]; };
    unknown-external-objects-key = configBase // { external-objects.foo = 1; };
    external-objects-enabled-no-bool = configBase // { external-objects.enabled = "yes"; };
    # Spec.json without objects/
    plugins-no-list = configBase // { plugins = site; };
    unknown-plugin-key = withSite { foo = 1; };
    plugin-no-command = configBase // { plugins = [ (removeAttrs site [ "command" ]) ]; };
    plugin-command-no-list = withSite { command = "./build.mjs"; };
    plugin-missing-path = withSite { path = "plugins/missing"; };
    plugin-path-no-directory = withSite { path = "docdir.toml"; };
    plugin-unknown-stage = withSite { after = "pdf"; };
    plugin-reserved-name = configBase // { plugins = configBase.plugins ++ [ (site // { name = "pdf"; }) ]; };
    plugin-twice = configBase // { plugins = configBase.plugins ++ [ site ]; };
    plugin-options-no-table = configBase // { site = "title"; };
    unknown-transform = configBase // { documents.Spec = spec // { transforms = [ "missing" ]; }; };
    transform-and-output = configBase // { documents.Spec = spec // { transforms = [ "site" ]; }; };
    missing-external-object = configBase // { external-objects = { enabled = true; dir = "missing-objects"; }; };
  };
  configFailures =
    lib.mapAttrsToList (n: _: "accepted ${n}")
      (lib.filterAttrs (n: c: (builtins.tryEval (fromConfig c).dist.drvPath).success) invalidConfigs)
    ++ lib.optional (lib.attrNames (fromConfig { inherit (configBase) schemas plugins; document = spec; }).documents != [ "Spec" ])
      "[document] is not named after src"
    ++ lib.optional (lib.attrNames (fromConfig { inherit (configBase) schemas plugins; document = spec // { name = "Other"; }; }).documents != [ "Other" ])
      "[document] ignores name"
    ++ lib.optional (!configured.documents.Spec.pdf.withIdentifierRegister)
      "documents.Spec.pdf.identifierRegister is ignored"
    ++ lib.optional (configured.documents.Index ? pdf)
      "documents.Index builds an output that is not configured"
    ++ lib.optional (configured.cache != { dir = "docdir-cache"; mode = "offline"; })
      "cache defaults"
    ++ lib.optional (map (s: s.name) configured.gatherPlan != [ "Issues" ])
      "gatherPlan contains other sources than [[jira]]"
    ++ lib.optional (!lib.hasSuffix "/tests/fixtures/config/docdir-cache/jira/Issues" (builtins.head configured.gatherPlan).dir)
      "cache entry of Issues"
    ++ lib.optional (!lib.hasSuffix "/tests/fixtures/config/docdir-cache/external-objects" configured.externalObjects.dir)
      "external objects default to the cache"
    ++ lib.optional (configured.documents.Spec ? list || !(configured.documents.Spec ? notice))
      "stages of documents.Spec";
in
{
  checks = {
    lib = runCommandLocal "docdir-lib-tests" { } (
      if libTests == [ ] then ''
        touch "$out"
      '' else ''
        echo ${lib.escapeShellArg (builtins.toJSON libTests)}
        exit 1
      ''
    );

    config = runCommandLocal "docdir-config-test" { nativeBuildInputs = [ pkgs.poppler-utils pkgs.jq ]; } (
      if configFailures != [ ] then ''
        echo ${lib.escapeShellArg (lib.concatStringsSep "\n" configFailures)}
        exit 1
      '' else ''
        cd ${configured.dist}
        # [pdf] of the top level applies to all documents
        pdftotext Spec/pdf/Spec.pdf - | grep -q 'Configured Title: Configured Specification'
        test -f Spec/html/Spec.html
        test ! -e Spec/pdf/nix-support
        # the collection contains Spec and the DOORS module, which references the Jira issue DEMO-1
        test -f Index/html/Spec.html
        grep -q DEMO-1 Index/html/Reqs.html
        test ! -e Index/pdf
        # the logo of docs/Spec/2_Logo from the cache, in the catalog of Spec
        cmp Spec/html/objects/*.svg ${./fixtures/external-objects/logo.svg}
        grep -q 'href="Spec-external-objects.html#urn:hash:sha256:13589893' Spec/html/Spec.html
        pdftotext Spec/pdf/Spec.pdf - | grep -q 'External Objects for'
        # Index uses the catalog of Spec, it has no own catalog for the same objects
        test -f Index/html/Spec-external-objects.html
        test ! -e Index/html/Index-external-objects.html
        # the plugin site: options of the document before those of the top level, objects
        grep -q '<title>Specification</title>' Spec/site/index.html
        test "$(jq -c . Spec/site/site.json)" = '{"document":"Spec","options":{"theme":"default","title":"Specification"}}'
        cmp Spec/site/objects/*.svg ${./fixtures/external-objects/logo.svg}
        test ! -e Spec/site/nix-support
        # the plugin notice changes the document for all outputs, but not the collection which contains it
        grep -q '>Intro Added by a plugin<' Spec/site/index.html
        grep -q 'Added by a plugin' Spec/html/Spec.html
        pdftotext Spec/pdf/Spec.pdf - | grep -q 'Added by a plugin'
        test ! -e Spec/notice
        # items changed by a plugin are annotated
        grep -q 'The plugin notice changed this item' Spec/html/Spec.html
        if grep -r 'Added by a plugin' Index; then exit 1; fi
        # sources build no output by default
        test ! -e Issues
        test ! -e Reqs
        touch "$out"
      ''
    );

    plugin-interface = interfaceTest;

    # what a plugin in transforms may change, see tests/plugin-guard.py
    plugin-guard = runCommandLocal "docdir-plugin-guard-test" { nativeBuildInputs = [ docdir.saxon pkgs.python3 ]; } ''
      python3 ${./plugin-guard.py} ${../pkgs/build-support/plugin/guard.xslt} \
        ${docdir.doc.examples.WorkingDir.full} ${docdir.doc.examples.WorkingDir.prep4}
      touch "$out"
    '';

    # docdir gather-jira-entry against a local Jira, see tests/jira-mock.py
    gather-jira = runCommandLocal "docdir-gather-jira-test"
      { nativeBuildInputs = [ docdirCli pkgs.python3 pkgs.jq pkgs.diffutils ]; } ''
      python3 ${./jira-mock.py} 8080 reader secret-password-1234 ${./fixtures/jira} requests.log &
      python3 -c 'import socket, time
      for i in range(100):
          try: socket.create_connection(("127.0.0.1", 8080)).close(); break
          except OSError: time.sleep(0.1)'

      # same file names and JSON content, gather-jira formats the JSON on its own
      sameIssues() {
        diff <(ls "$1") <(ls -I manifest.json -I inputs.json "$2")
        for f in "$1"/*.json; do
          diff <(jq -S . "$f") <(jq -S . "$2/$(basename "$f")")
        done
      }

      echo "machine 127.0.0.1 login reader password secret-password-1234" > netrc
      export NETRC=$PWD/netrc
      docdir gather-jira-entry cache/jira/Issues Issues http://127.0.0.1:8080 "project in (DEMO, TOOL)" 2> gather.log

      # the issues as written by gather-jira, three issues on two pages
      sameIssues ${./fixtures/jira} cache/jira/Issues
      test "$(grep -c /rest/api/2/search requests.log)" = 2
      jq -e '.url == "http://127.0.0.1:8080" and .jql == "project in (DEMO, TOOL)"' cache/jira/Issues/inputs.json
      jq -e '.source == "jira" and .name == "Issues" and (.contentHash | startswith("sha256:")) and (.gatheredAt | test("^[0-9-]+T"))' \
        cache/jira/Issues/manifest.json

      # credentials are neither in the cache nor in the log
      ! grep -r secret-password cache gather.log

      # a failed download keeps the cache entry
      echo "machine 127.0.0.1 login reader password wrong" > netrc
      ! docdir gather-jira-entry cache/jira/Issues Issues http://127.0.0.1:8080 "project in (DEMO, TOOL)" 2> failed.log
      grep -q "cache entry cache/jira/Issues is unchanged" failed.log
      sameIssues ${./fixtures/jira} cache/jira/Issues
      test "$(ls cache/jira)" = Issues

      touch "$out"
    '';

    # links of the text to abbreviations and terms, the text of the item long contains 5000 of them
    auto-link-glo = runCommandLocal "docdir-auto-link-glo-test" { nativeBuildInputs = [ docdir.saxon ]; } ''
      long=$(printf 'see ABC now %.0s' {1..5000})
      substitute ${./fixtures/auto-link-glo/fragment.xml} in.xml --replace-fail LONG "$long"
      saxon-chain in.xml ${../pkgs/build-support/transform-full/prep1/1_auto-link-glo.xslt} \
        ${./fixtures/auto-link-glo/links.xslt} > links.txt
      diff ${./fixtures/auto-link-glo/links.txt} links.txt
      touch "$out"
    '';

    # sh and rust implementation have to create the same store
    store-add-item = docdir.tests.docdir--store-add-item;

    csf2x = runCommandLocal "docdir-csf2x-test" { nativeBuildInputs = [ docdir.csf2x ]; } ''
      cp ${../pkgs/csf2x}/{test.json,fixture.csv} .
      csf2x ./test.csv < ./test.json
      diff ./test.csv ./fixture.csv
      csf2x ./test.xlsx < ./test.json
      xlsx2csf ./out.json < ./test.xlsx
      diff --ignore-all-space ./out.json ./test.json
      touch "$out"
    '';

    json2ics = runCommandLocal "docdir-json2ics-test" { nativeBuildInputs = [ docdir.json2ics ]; } ''
      json2ics < ${../pkgs/json2ics/test.json} > out.ics
      grep -q '^BEGIN:VCALENDAR' out.ics
      touch "$out"
    '';

    # the action of action.yml, see doc/DD, chapter CI Systems
    action = runCommandLocal "docdir-action-test" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
      cp -r ${../action} action
      chmod -R u+w action
      patchShebangs action
      shellcheck action/*.sh ${./action-test.sh}
      bash ${./action-test.sh} action
      touch "$out"
    '';

    # GitHub workflows and Dependabot: syntax (actionlint) and security (zizmor), scripts of the image workflows (shellcheck)
    workflows = runCommandLocal "docdir-workflows-test"
      { nativeBuildInputs = with pkgs; [ actionlint shellcheck zizmor ]; } ''
      cp -r ${../.github} .github
      cp ${../action.yml} action.yml
      chmod -R u+w .github
      actionlint .github/workflows/*.yml
      shellcheck ${../pkgs/docker-image/push.sh} ${./image-test.sh} ${./image-push-test.sh} ${./plugin-test.sh}
      HOME="$TMPDIR" zizmor --offline --persona=pedantic --no-progress .github action.yml
      touch "$out"
    '';

    # no credentials in the sources
    secrets = runCommandLocal "docdir-secrets-test" { nativeBuildInputs = [ pkgs.gitleaks ]; } ''
      gitleaks dir ${lib.cleanSource ../.} --no-banner --redact
      touch "$out"
    '';

    # the tests of these packages run while building them
    inherit (docdir)
      core
      compile-workdir
      csv2json
      docdir-hash
      import-files
      store-add-item-rust
      tree2dir
      xslt-url-parser
      yaml2json
      yaml2xml;
    dd-uri-c14n = docdir.lua.pkgs.dd-uri-c14n;
  } // builtins.listToAttrs (map (t: lib.nameValuePair "golden-${t.goldenName}" t) goldenTests);

  update-golden = golden.updateScript goldenTests;
}
