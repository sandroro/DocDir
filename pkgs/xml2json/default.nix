{ python3
}: python3.pkgs.buildPythonApplication {
  pname = "xml2json";
  version = "0.0.1";
  src = ./.;

  pyproject = true;
  build-system = with python3.pkgs; [ setuptools ];

  dependencies = with python3.pkgs; [ xmltodict ];
}
