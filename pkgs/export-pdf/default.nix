{ stdenvNoCC
, artwork
, redo-apenwarr
, makeWrapper
, lib
, texlive-context
, librsvg
, saxonb
, getopt
, dejavu_fonts
, time
, xslt-url-parser
, pipeline
, writeText
}:
let
  libs = [
    getopt
    librsvg # SVG figures, see preamble.tex
    texlive-context
    saxonb
  ];

  includeTex = files: writeText "custom.tex" ''
    ${lib.concatStrings (map (x: ''
      \input ${x}
    '') files)}
  '';

  OSFONTDIR = "${dejavu_fonts}/share/fonts/truetype";

  self = stdenvNoCC.mkDerivation {
    name = "docdir-export-pdf";

    src = ./.;

    ARTWORK = "${artwork}";
    inherit OSFONTDIR;

    buildInputs = [
      redo-apenwarr
      makeWrapper
    ] ++ libs;

    postInstall = ''
      cp -t $out/lib "${xslt-url-parser}/lib/xslt/url-parser.xslt"
      wrapProgram $out/bin/docdir-export-pdf \
        --prefix PATH ":" ${lib.makeBinPath libs} \
        --set OSFONTDIR "${OSFONTDIR}" \
        --set DOCDIR_EXPORT_PDF "$out"
    '';

    passthru.mkDerivation = lib.makeOverridable ({ src, buildId ? "", deploy ? false, withIdentifierRegister ? false, dname ? src.dname, schemas ? src.schemas, xsltInputs ? [ ], texInputs ? [], buildInputs ? [ ], meta ? { }, ... } @args:
      stdenvNoCC.mkDerivation ({
        inherit dname schemas;
        name = "dd-pdf-${dname}";
        inherit buildInputs;
        nativeBuildInputs = [ self time ];
        outputs = [ "out" "tex" ];
        unpackCmd = ''
          # resolve all symlinks into nix-store
          cp --reflink=auto --no-preserve=mode -Lr $curSrc src
          sourceRoot="src"
        '';
        buildPhase = ''
          runHook preBuild
          cp ${pipeline.includeXslt xsltInputs} project.xslt
          cp ${includeTex texInputs} custom.tex
          # fontconfig writes its cache to HOME, outside of the build directory without sandbox
          export HOME=$TMPDIR
          # ConTeXt writes its font cache there as well, the format is read from the package;
          # without sandbox the store is writable, parallel builds would share the cache
          export TEXMFCACHE="$TMPDIR/texmf-cache;${texlive-context}/share/texmf-var"
          docdir-export-pdf ./. "${buildId}" "${toString deploy}" "${toString withIdentifierRegister}"
          runHook postBuild
        '';
        installPhase = ''
          runHook preInstall
          mkdir -p "$out"/nix-support "$tex"
          cp fragment.pdf "$out"/${dname}.pdf
          cp document.tex "$tex"
          echo "doc-pdf pdf "$out"/${dname}.pdf" > $out/nix-support/hydra-build-products
          cp metrics $out/nix-support/hydra-metrics
          runHook postInstall
        '';
        meta = lib.recursiveUpdate
          {
            schedulingPriority = src.meta.schedulingPriority - 1;
            # luatex can result in an infinite loop consuming more and more RAM depending on the content.
            # we expect our pdfs to be created within 20min:
            maxSilent = 1200;
          }
          meta;
      } // removeAttrs args [ "buildInputs" "meta" ]));
  };
in
self
