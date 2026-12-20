{ pkgs }:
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
  };
  configFailures =
    lib.mapAttrsToList (n: _: "accepted ${n}")
      (lib.filterAttrs (n: c: (builtins.tryEval (fromConfig c).dist.drvPath).success) invalidConfigs)
    ++ lib.optional (lib.attrNames (fromConfig { inherit (configBase) schemas; document = spec; }).documents != [ "Spec" ])
      "[document] is not named after src"
    ++ lib.optional (lib.attrNames (fromConfig { inherit (configBase) schemas; document = spec // { name = "Other"; }; }).documents != [ "Other" ])
      "[document] ignores name"
    ++ lib.optional (!configured.documents.Spec.pdf.withIdentifierRegister)
      "documents.Spec.pdf.identifierRegister is ignored"
    ++ lib.optional (configured.documents.Index ? pdf)
      "documents.Index builds an output that is not configured";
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

    config = runCommandLocal "docdir-config-test" { nativeBuildInputs = [ pkgs.poppler-utils ]; } (
      if configFailures != [ ] then ''
        echo ${lib.escapeShellArg (lib.concatStringsSep "\n" configFailures)}
        exit 1
      '' else ''
        cd ${configured.dist}
        # [pdf] of the top level applies to all documents
        pdftotext Spec/pdf/Spec.pdf - | grep -q 'Configured Title: Configured Specification'
        test -f Spec/html/Spec.html
        test ! -e Spec/pdf/nix-support
        # the collection contains Spec
        test -f Index/html/Spec.html
        test ! -e Index/pdf
        touch "$out"
      ''
    );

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

    # GitHub workflows and Dependabot: syntax (actionlint) and security (zizmor)
    workflows = runCommandLocal "docdir-workflows-test"
      { nativeBuildInputs = with pkgs; [ actionlint shellcheck zizmor ]; } ''
      cp -r ${../.github} .github
      chmod -R u+w .github
      actionlint .github/workflows/*.yml
      HOME="$TMPDIR" zizmor --offline --persona=pedantic --no-progress .github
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
