# DocDir command line, see doc/DD/85_Cnfg
# DOCDIR_FLAKE: flake reference of DocDir, set by the package

usage() {
  cat <<EOF
Usage: docdir build [--config FILE] [--out DIR] [-- NIX-ARGS...]

Builds the documents of a docdir.toml and copies the outputs to DIR/<document>/<output>/.

  --config FILE  configuration, default: docdir.toml
  --out DIR      output directory, default: dist
  NIX-ARGS       passed to nix build, e.g. --print-build-logs
EOF
}

build() {
  local config=docdir.toml out=dist
  while [ $# -gt 0 ]; do
    case "$1" in
      --config) config=${2:?--config needs a file}; shift 2 ;;
      --out) out=${2:?--out needs a directory}; shift 2 ;;
      --) shift; break ;;
      -h | --help) usage; exit 0 ;;
      *) echo "docdir build: unknown argument $1" >&2; usage >&2; exit 2 ;;
    esac
  done

  if [ ! -f "$config" ]; then
    echo "docdir build: configuration $config not found" >&2
    exit 1
  fi
  config=$(realpath "$config")

  local result
  # shellcheck disable=SC2016 # the Nix expression is not expanded by the shell
  result=$(nix build \
    --extra-experimental-features "nix-command flakes" \
    --impure --no-link --print-out-paths \
    --argstr flake "$DOCDIR_FLAKE" \
    --argstr config "$config" \
    --expr '{ flake, config }:
      let
        docdir = (builtins.getFlake flake).legacyPackages.${builtins.currentSystem}.docdir;
        file = /. + config;
      in
      (docdir.fromConfig {
        root = dirOf file;
        config = builtins.fromTOML (builtins.readFile file);
      }).dist' \
    "$@")

  # outputs of earlier builds of the same documents are replaced
  mkdir -p "$out"
  local doc
  for doc in "$result"/*; do
    rm -rf "${out:?}/$(basename "$doc")"
    cp -r --no-preserve=mode "$doc" "$out"/
  done
  echo "$out"
}

case "${1:-}" in
  build) shift; build "$@" ;;
  -h | --help) usage ;;
  *) usage >&2; exit 2 ;;
esac
