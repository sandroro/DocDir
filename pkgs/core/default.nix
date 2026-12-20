{ stdenvNoCC
, redo-apenwarr
, libxml2
, coreutils
, makeWrapper
, lib
, util-linux
, writeText
, shellcheck
, jing
, docdir-hash
}:
let

  scripts = [
    { name = "docdir-c14n"; libs = [ ]; }
    { name = "docdir-gen-name"; libs = [ util-linux ]; }
    { name = "docdir-include"; libs = [ ]; }
    { name = "docdir-name"; libs = [ ]; }
  ];

  self = stdenvNoCC.mkDerivation {
    name = "docdir-core";
    src = ./.;
    doCheck = true;
    nativeBuildInputs = [
      makeWrapper
      jing
      redo-apenwarr
      shellcheck
    ] ++ (lib.concatMap (sh: sh.libs) (scripts));

    postFixup = ''
      sed -i $out/lib/docdir-core/docdir.bash \
        -e 's,\(xmllint \),${libxml2}/bin/\1,g' \
        -e 's,\(docdir-hash \),${docdir-hash}/bin/\1,g'
    '' + (lib.concatMapStrings
      (sh: ''
        wrapProgram $out/bin/${sh.name} \
          --set PATH ${lib.makeBinPath (sh.libs ++ [ coreutils ])} \
          --set DOCDIR_CORE "$out/lib/docdir-core"
      '')
      scripts);

    passthru.buildSchema = schemas:
      writeText "all.rnc" ''
        include "${self}/lib/docdir-core/docdir.rnc"
        include "${self}/lib/docdir-core/bib.meta.item.rnc"
        include "${self}/lib/docdir-core/glo.meta.item.rnc"
        include "${self}/lib/docdir-core/kdm.meta.item.rnc"
        include "${self}/lib/docdir-core/release.meta.annotation.rnc"
        ${lib.concatStrings (map (s: ''
          include "${s}"
        '') schemas)}
      '';

  };
in
self
