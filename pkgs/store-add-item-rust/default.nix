{ rustPackages
, redo-apenwarr
, file
}: rustPackages.rustPlatform.buildRustPackage {
  name = "docdir--store-add-item-rust";
  src = ./.;

  cargoLock.lockFile = ./Cargo.lock;

  FILE_PATH = "${file}/bin/file";

  postCheck = ''
    redo check
  '';

  nativeBuildInputs = [
    redo-apenwarr
    rustPackages.clippy
    rustPackages.rustfmt
  ];
}
