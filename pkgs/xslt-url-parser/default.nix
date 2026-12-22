{ stdenvNoCC
, saxon
, bash
}: stdenvNoCC.mkDerivation {
  name = "xslt-url-parser";
  src = ./.;

  doCheck = true;

  checkPhase = ''
    ${bash}/bin/bash ./testparseURL testInput.xml testOutputExpc.xml
  '';

  nativeBuildInputs = [ saxon ];

  installPhase = ''
    install -D -t $out/lib/xslt url-parser.xslt
  '';
}
