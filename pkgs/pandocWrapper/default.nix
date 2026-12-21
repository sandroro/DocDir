{ pandoc
, runCommandNoCC
, buildEnv
, texlive-context
, lib
, export-pdf
, makeWrapper
, librsvg
, cmd ? "pandoc"
, plugins ? [ ]
}:
let
  data = runCommandNoCC "pandoc-docdir" {} ''
    mkdir -p $out
    cp -r ${./data}/* $out/.
    substituteInPlace $out/defaults/docdir-pdf.yaml \
      --replace '$TEXINPUTS' "${export-pdf}/lib"
  '';
  env = buildEnv {
    name = "pandoc-user-data";
    paths = [
      data
    ] ++ plugins;
  };

  self = runCommandNoCC cmd {
    nativeBuildInputs = [
      makeWrapper
      # dev env
      librsvg
      texlive-context
    ];
    passthru.defaults = lib.importJSON ./data/defaults/docdir-pdf.yaml;
    passthru.mkDerivation = lib.makeOverridable ({ src, input ? "main.md", output ? "document.pdf", extraArgs ? [ "-d docdir-pdf" ], buildInputs ? []}:
      runCommandNoCC "pandoc-${output}" {
        buildInputs = [
          self
        ] ++ buildInputs;
      } ''
        mkdir -p $out/nix-support
        cp -r ${src}/* .
        pandoc --fail-if-warnings --verbose ${lib.concatStringsSep " " extraArgs} ${input} -o $out/${output}
        echo "doc output $out/${output}" > $out/nix-support/hydra-build-products
      '');
  } ''
    mkdir -p $out/bin
    makeWrapper ${pandoc}/bin/pandoc $out/bin/pandoc \
      --inherit-argv0 \
      --add-flags '--data-dir "${env}"' \
      --prefix PATH : "${lib.makeBinPath [ librsvg texlive-context ]}" \
      --set OSFONTDIR "${export-pdf.OSFONTDIR}"

    # check
    $out/bin/${cmd} -d docdir-pdf ${./.}/test.md -o "$(mktemp).tex"
  '';
in
self
