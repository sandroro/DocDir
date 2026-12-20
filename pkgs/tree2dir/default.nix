{ rustPackages
, redo-apenwarr
}: rustPackages.rustPlatform.buildRustPackage {
  name = "tree2dir";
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
