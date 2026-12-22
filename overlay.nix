final: prev:
let
  inherit (prev) lib;

  callPackage = final.newScope (
    final.__splicedPackages.docdir
    // { inherit callPackage; }
  );

  sameStoreOutput = a: b: final.runCommandLocal "sameOutput" { } ''diff -r '${a}' '${b}' > "$out"'';

  build-support = import ./pkgs/build-support { inherit callPackage; inherit (final) lib; };

  docdir = {
    doc = callPackage ./doc { };

    # TODO: Move to a proper place (flake.nix)
    tests = {
      docdir--store-add-item =
        let
          outputs = map
            (d: (docdir.compile-workdir.override { store-add-item = d; }).mkDerivation { src = docdir.doc.examples.WorkingDir.store.dir; }
            ) [ docdir.store-add-item-sh docdir.store-add-item-rust ];
        in
        sameStoreOutput (builtins.elemAt outputs 0) (builtins.elemAt outputs 1);
    };

    inherit (build-support)
      addOrigin
      buildPlantuml
      deploy
      doors
      external-objects
      export-simple
      fromConfig
      jira
      json2rnc
      pipeline
      redo-files
      transform-full
      user
      wrapDirFrom;

    compile-workdir = callPackage ./pkgs/compile-workdir {
      store-add-item = docdir.store-add-item-rust;
      ditaa = final.ditaa.override { inherit (docdir) jre; };
      jing = final.jing-trang.override { jre_headless = docdir.jre; };
    };
    core = callPackage ./pkgs/core { };
    docdir-hash = callPackage ./pkgs/docdir-hash { };
    export-html = callPackage ./pkgs/export-html { };
    export-metric = callPackage ./pkgs/export-metric { };
    export-pdf = callPackage ./pkgs/export-pdf { };
    import-doors = callPackage ./pkgs/import-doors { };
    import-files = callPackage ./pkgs/import-files { };
    import-jira = callPackage ./pkgs/import-jira { };
    store-add-item-rust = callPackage ./pkgs/store-add-item-rust { };
    store-add-item-sh = callPackage ./pkgs/store-add-item-sh { };

    artwork = ./pkgs/artwork;
    csf2x = callPackage ./pkgs/csf2x { };
    csv2json = callPackage ./pkgs/csv2json { };
    doors-unrtf = callPackage ./pkgs/doors-unrtf { };
    gather-doors = callPackage ./pkgs/gather-doors { };
    gather-jira = callPackage ./pkgs/gather-jira { };
    gather-object-meta = callPackage ./pkgs/gather-object-meta { };
    gather-user = callPackage ./pkgs/gather-user { };
    jq = callPackage ./pkgs/third-party/jq { inherit (final) jq; };
    plantuml = callPackage ./pkgs/third-party/plantuml { };
    jqPkgs = callPackage ./pkgs/jqPkgs { };
    jqWrapper = callPackage ./pkgs/jqWrapper { };
    json2ics = callPackage ./pkgs/json2ics { };
    json2lua = callPackage ./pkgs/json2lua { };
    ldap2user-db = callPackage ./pkgs/ldap2user-db { };
    lua = (
      # lua version has to match with pandoc used lua version, see package compile-workdir
      if (lib.versionOlder final.pandoc.version "2.19") then final.lua5_3 else final.lua5_4
    ).override { packageOverrides = import ./pkgs/luaPkgs/overlay.nix; };
    luajit = prev.luajit.override { packageOverrides = import ./pkgs/luaPkgs/overlay.nix; };
    nix-prefetch-urls = callPackage ./pkgs/nix-prefetch-urls { };
    pandocWrapper = callPackage ./pkgs/pandocWrapper { };
    runAndPush = callPackage ./pkgs/runAndPush { };
    tree2dir = callPackage ./pkgs/tree2dir { };
    win-doors-installer = callPackage ./pkgs/win-doors-installer { };
    wine-doors = callPackage ./pkgs/wine-doors { };
    xml2json = callPackage ./pkgs/xml2json { };
    xslt-url-parser = callPackage ./pkgs/xslt-url-parser { };
    yaml2json = callPackage ./pkgs/yaml2json { };
    yaml2xml = callPackage ./pkgs/yaml2xml { };

    # 3rd party
    # one small Java runtime for plantuml, ditaa and jing-trang, instead of two JDKs
    # saxonb stays on Java 8, regular expressions of Java 21 change the implicit links
    jre = final.jre_minimal.override {
      modules = [ "java.base" "java.desktop" "java.logging" "java.management" "java.naming" "java.prefs" "java.scripting" "java.sql" "java.xml" "jdk.unsupported" "jdk.xml.dom" ];
    };
    html-tidy = callPackage ./pkgs/third-party/html-tidy { inherit (final) html-tidy; };
    ldif2json = callPackage ./pkgs/third-party/ldif2json { };
    redo-apenwarr = final.redo-apenwarr.overrideAttrs (old: {
      patches = [ ./pkgs/third-party/redo-apenwarr/use-nix-build-cores-as-default.patch ./pkgs/third-party/redo-apenwarr/skipDir.patch ];
      # no /bin in the build sandbox; newer nixpkgs already substitute some of these paths
      postPatch = (old.postPatch or "") + ''
        sed -i -e 's,/bin/pwd,pwd,' do
        sed -i -e 's,/bin/ls,ls,' t/all.do t/clean.do
      '';
    });
    redo-c = callPackage ./pkgs/third-party/redo-c { inherit (final.pkgsStatic) stdenv; };
    saxonb = callPackage ./pkgs/third-party/saxon { };
    texlive-context = callPackage ./pkgs/third-party/texlive-context { };
    unrtf = callPackage ./pkgs/third-party/unrtf { inherit (final) unrtf; };
  };
in
{
  inherit docdir;
  lib = prev.lib.extend (fin: pre: {
    docdir = (import ./lib fin);
  });
}
