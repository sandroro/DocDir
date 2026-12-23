{ lib, stdenvNoCC, runCommandLocal, writeText, makeWrapper, makeFontsConf, dejavu_fonts, librsvg, poppler-utils, mermaid-cli, playwright-driver }:

let
  # Mermaid needs a browser for its layout: the headless shell is a quarter of the size of chromium
  browser = runCommandLocal "chromium-headless-shell" { meta.mainProgram = "chrome-headless-shell"; } ''
    mkdir -p $out/bin
    ln -s ${playwright-driver.components.chromium-headless-shell}/*/chrome-headless-shell $out/bin/
  '';

  cli = (mermaid-cli.override { chromium = browser; }).overrideAttrs (old: {
    # half of the size is not used: source maps and the sources of ZenUML, whose bundle in @mermaid-js is self-contained
    postInstall = (old.postInstall or "") + ''
      modules=$out/lib/node_modules/@mermaid-js/mermaid-cli/node_modules
      find "$modules" -name '*.map' -delete
      rm -r "$modules"/{@napi-rs,@zenuml,react-aria,react-stately}
      # links to commands of the removed packages
      find "$modules" -xtype l -delete
    '';
  });

  config = writeText "mermaid.json" (builtins.toJSON rec {
    # rsvg-convert of the PDF export does not support HTML in SVG (foreignObject), the texts would be missing
    htmlLabels = false;
    flowchart = { inherit htmlLabels; };
    class = { inherit htmlLabels; };
    # the same diagram has to result in the same object
    deterministicIds = true;
    handDrawnSeed = 1;
    # the font of the PDF export, the layout depends on it
    fontFamily = "DejaVu Sans";
    # can not be changed by a diagram: the defaults of Mermaid and the settings above, which the export relies on
    secure = [ "secure" "securityLevel" "startOnLoad" "maxTextSize" "suppressErrorRendering" "maxEdges" ]
      ++ [ "htmlLabels" "deterministicIds" "handDrawnSeed" ];
  });

  # builds have no user namespaces in the Docker image, where they run as root
  puppeteerConfig = writeText "puppeteer.json" (builtins.toJSON { args = [ "--no-sandbox" ]; });
in
stdenvNoCC.mkDerivation {
  pname = "mermaid";
  inherit (cli) version;

  nativeBuildInputs = [ makeWrapper librsvg poppler-utils ];

  buildCommand = ''
    mkdir -p $out/bin
    makeWrapper ${cli}/bin/mmdc $out/bin/mmdc \
      --set FONTCONFIG_FILE ${makeFontsConf { fontDirectories = [ dejavu_fonts ]; }} \
      --add-flags "--quiet --configFile ${config} --puppeteerConfigFile ${puppeteerConfig}"

    # the texts are visible in a PDF, for the kinds of diagrams which use HTML by default
    printf '%s\n' 'flowchart LR' 'a[Größe] -->|edge| b' > flowchart.mmd
    printf '%s\n' 'classDiagram' 'Größe <|-- edge' > class.mmd
    printf '%s\n' 'stateDiagram-v2' 'Größe --> b: edge' > state.mmd
    printf '%s\n' 'erDiagram' '"Größe" ||--o{ b : edge' > er.mmd
    printf '%s\n' 'mindmap' '  Größe' '    edge' > mindmap.mmd
    # a diagram can not enable HTML
    printf '%s\n' '%%{init: {"htmlLabels": true, "flowchart": {"htmlLabels": true}}}%%' 'flowchart LR' 'a[Größe] -->|edge| b' > init.mmd
    for f in *.mmd; do
      echo "test $f"
      $out/bin/mmdc -i $f -o 1.svg
      $out/bin/mmdc -i $f -o 2.svg
      cmp 1.svg 2.svg
      rsvg-convert --format=pdf 1.svg | pdftotext - text
      grep -q Größe text
      grep -q edge text
    done

    # an error is no diagram
    echo 'flowchart LR --> [' > error.mmd
    if $out/bin/mmdc -i error.mmd -o error.svg; then exit 1; fi
  '';

  passthru = { inherit cli browser; };

  meta = {
    description = "Draw diagrams using a Markdown-inspired text description";
    homepage = "https://mermaid.js.org";
    license = lib.licenses.mit;
    mainProgram = "mmdc";
    platforms = [ "x86_64-linux" ];
  };
}
