{ lib, stdenv, fetchurl, makeWrapper, jre, graphviz }:

stdenv.mkDerivation rec {
  version = "1.2026.10";
  pname = "plantuml";

  src = fetchurl {
    # the release jar, plantuml of nixpkgs is built with a full JDK as runtime
    # DocDir does not render PDF with PlantUML, the variant plantuml-pdf is not needed
    url = "https://github.com/plantuml/plantuml/releases/download/v${version}/plantuml-${version}.jar";
    hash = "sha256-6byeay63FejAySnz3LX8GSO+E/N1mbCcKTxm01TohoY=";
  };

  nativeBuildInputs = [ makeWrapper ];

  buildCommand = ''
    install -Dm644 $src $out/lib/plantuml.jar

    mkdir -p $out/bin
    # docdir.jre, shared by all Java tools
    makeWrapper ${jre}/bin/java $out/bin/plantuml \
      --argv0 plantuml \
      --add-flags "-Djava.awt.headless=true" \
      --set GRAPHVIZ_DOT ${graphviz}/bin/dot \
      --add-flags "-jar $out/lib/plantuml.jar"

    $out/bin/plantuml -help
  '';

  meta = with lib; {
    description = "Draw UML diagrams using a simple and human readable text description";
    homepage = "http://plantuml.sourceforge.net/";
    # "plantuml -license" says GPLv3 or later
    license = licenses.gpl3Plus;
    maintainers = with maintainers; [ bjornfor Mogria ];
    platforms = platforms.unix;
  };
}
