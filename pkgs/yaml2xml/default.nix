{ rustPackages
, redo-apenwarr
}: rustPackages.rustPlatform.buildRustPackage {
  name = "yaml2xml";
  src = ./.;

  cargoLock.lockFile = ./Cargo.lock;

  postCheck = ''
    redo check
  '';

  nativeBuildInputs = [
    redo-apenwarr
    rustPackages.clippy
    rustPackages.rustfmt
  ];
}
