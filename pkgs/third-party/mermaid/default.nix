{ lib, stdenvNoCC, runCommandLocal, writeText, fetchurl, makeWrapper, dejavu_fonts, librsvg, poppler-utils, mermaid-cli, playwright-driver }:

let
  # newer than the version of mermaid-cli in nixpkgs: 12.0.0 does not center the texts of mindmaps without HTML
  version = "12.4.1";
  src = fetchurl {
    url = "https://registry.npmjs.org/mermaid/-/mermaid-${version}.tgz";
    hash = "sha256-RRUApz8/JPbJc7pIndEs3vo5NRHRTDQlA3tboCKjTdY=";
  };

  # Mermaid needs a browser for its layout: the headless shell is a quarter of the size of chromium
  browser = runCommandLocal "chromium-headless-shell" { meta.mainProgram = "chrome-headless-shell"; } ''
    mkdir -p $out/bin
    ln -s ${playwright-driver.components.chromium-headless-shell}/*/chrome-headless-shell $out/bin/
  '';

  cli = (mermaid-cli.override { chromium = browser; }).overrideAttrs (old: {
    # half of the size is not used: source maps and the sources of ZenUML, whose bundle in @mermaid-js is self-contained
    postInstall = (old.postInstall or "") + ''
      modules=$out/lib/node_modules/@mermaid-js/mermaid-cli/node_modules
      # the bundle for the browser is self-contained, the other modules do not have to match
      rm -r "$modules"/mermaid
      mkdir "$modules"/mermaid
      tar xzf ${src} --strip-components=1 -C "$modules"/mermaid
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
    # the background is translucent by default, the edge would cross out its text
    themeCSS = ".edgeLabel rect { opacity: 1; }";
    # can not be changed by a diagram: the defaults of Mermaid and the settings above, which the export relies on
    secure = [ "secure" "securityLevel" "startOnLoad" "maxTextSize" "suppressErrorRendering" "maxEdges" ]
      ++ [ "htmlLabels" "deterministicIds" "handDrawnSeed" ];
  });

  # only the font above: makeFontsConf adds the fonts and settings of the system,
  # the same diagram would have another size without the sandbox of Nix, as in the Docker image
  fontsConf = writeText "fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <dir>${dejavu_fonts}/share/fonts</dir>
      <cachedir prefix="xdg">fontconfig</cachedir>
    </fontconfig>
  '';

  # builds have no user namespaces in the Docker image, where they run as root
  puppeteerConfig = writeText "puppeteer.json" (builtins.toJSON { args = [ "--no-sandbox" ]; });
in
stdenvNoCC.mkDerivation {
  pname = "mermaid";
  inherit version;

  nativeBuildInputs = [ makeWrapper librsvg poppler-utils ];

  buildCommand = ''
    mkdir -p $out/bin
    makeWrapper ${cli}/bin/mmdc $out/bin/mmdc \
      --set FONTCONFIG_FILE ${fontsConf} \
      --run 'export XDG_CACHE_HOME="''${XDG_CACHE_HOME:-''${TMPDIR:-/tmp}/mermaid-cache}"' \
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

    # the text is centered: moved to the left by the half of its width
    $out/bin/mmdc -i mindmap.mmd -o mindmap.svg
    grep -q 'class="label" style="" transform="translate(-' mindmap.svg
    if grep -q 'class="label" style="" transform="translate(0,' mindmap.svg; then exit 1; fi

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
