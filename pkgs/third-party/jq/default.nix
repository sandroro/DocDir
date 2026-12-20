# jq 1.6 with DocDir patches (sha256, pretty) and basic.jq.
# Defined on its own instead of overriding the jq of nixpkgs,
# which follows newer jq releases and changes its build.
{ lib
, stdenv
, fetchFromGitHub
, autoreconfHook
, oniguruma
, openssl
}:
stdenv.mkDerivation rec {
  pname = "jq";
  version = "1.6";

  src = fetchFromGitHub {
    owner = "stedolan";
    repo = pname;
    rev = "${pname}-${version}";
    sha256 = "1fnf2m46ya7r7afkcb8ba2j0sc4a85m749sh9jz64g4hx6z3r088";
  };

  patches = [
    ./sha256-1.6.patch
    ./pretty-1.6.patch
  ];

  postPatch = ''
    cat ${./basic.jq} >> src/builtin.jq
  '';

  # scripts/version reads the version from .git, which src does not contain
  preConfigure = ''
    echo "#!/bin/sh" > scripts/version
    echo "echo ${version}" >> scripts/version
    patchShebangs scripts/version
  '';

  nativeBuildInputs = [ autoreconfHook ];
  buildInputs = [ oniguruma openssl ];

  configureFlags = [
    "--disable-docs"
    # jq is linked to libjq
    "LDFLAGS=-Wl,-rpath,\\\${libdir}"
  ];

  # The configure checks of jq 1.6 call functions without declaration.
  # Since GCC 14 this is an error, strptime and gettimeofday were not found.
  env.NIX_CFLAGS_COMPILE = "-Wno-error=implicit-function-declaration";

  doInstallCheck = true;
  installCheckTarget = "check";

  meta = with lib; {
    description = "A lightweight and flexible command-line JSON processor";
    homepage = "https://stedolan.github.io/jq/";
    license = licenses.mit;
    platforms = platforms.unix;
  };
}
