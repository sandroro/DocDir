# DocDir command line, see doc/DD/85_Cnfg
# DOCDIR_FLAKE: flake reference of DocDir, set by the package
# DOCDIR_VERSION: version of DocDir, written to the manifest of a cache entry

usage() {
  cat <<EOF
Usage: docdir build [--config FILE] [--out DIR] [--cache-mode MODE] [-- NIX-ARGS...]
       docdir gather [--config FILE] [jira [NAME...]]
       docdir gather-jira-entry DIR NAME URL JQL

build      Builds the documents of a docdir.toml and copies the outputs to DIR/<document>/<output>/.
           Before, the cache is filled according to MODE.
gather     Downloads the [[jira]] sources of a docdir.toml into the cache, all or the given ones.
gather-jira-entry
           Downloads the issues of JQL from the Jira server URL into the cache entry DIR.

  --config FILE      configuration, default: docdir.toml
  --out DIR          output directory, default: dist
  --cache-mode MODE  offline, refresh-missing or refresh, default: cache.mode of the configuration
  NIX-ARGS           passed to nix build, e.g. --print-build-logs

Jira credentials are read from the netrc file NETRC, default: ~/.netrc.
EOF
}

fail() {
  echo "docdir: $*" >&2
  exit 1
}

# the configuration as absolute path
configFile() {
  [ -f "$1" ] || fail "configuration $1 not found"
  realpath "$1"
}

# evaluates an attribute of fromConfig: nix-command ATTR CONFIG ARGS...
fromConfig() {
  local cmd=$1 attr=$2 config=$3
  shift 3
  # shellcheck disable=SC2016 # the Nix expression is not expanded by the shell
  DOCDIR_CONFIG=$config nix "$cmd" \
    --extra-experimental-features "nix-command flakes" \
    --impure \
    --expr '
      let
        docdir = (builtins.getFlake (builtins.getEnv "DOCDIR_FLAKE")).legacyPackages.${builtins.currentSystem}.docdir;
        file = /. + builtins.getEnv "DOCDIR_CONFIG";
      in
      (docdir.fromConfig {
        root = dirOf file;
        config = builtins.fromTOML (builtins.readFile file);
      }).'"$attr" \
    "$@"
}

# one cache entry: the files of gather-jira, inputs.json and manifest.json
# an existing entry is replaced after a successful download only
gatherJiraEntry() {
  [ $# -eq 4 ] || { usage >&2; exit 2; }
  local dir=$1 name=$2 url=$3 jql=$4
  local tmp
  mkdir -p "$(dirname "$dir")"
  tmp=$(mktemp -d "$dir.tmp.XXXXXX")
  echo "docdir gather: jira $name" >&2
  if ! (cd "$tmp" && gather-jira --server "$url" "$jql"); then
    rm -rf "$tmp"
    fail "gather jira $name failed, the cache entry $dir is unchanged"
  fi
  jq -n --arg url "$url" --arg jql "$jql" '{ $url, $jql }' > "$tmp/inputs.json"
  local hash
  hash=$(cd "$tmp" && find . -type f ! -name manifest.json ! -name inputs.json -print0 \
    | sort -z | xargs -0 -r sha256sum | sha256sum | cut -d ' ' -f 1)
  jq -n \
    --arg name "$name" --arg url "$url" --arg jql "$jql" \
    --arg gatheredAt "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg docdirVersion "${DOCDIR_VERSION:-unknown}" \
    --arg contentHash "sha256:$hash" \
    '{ source: "jira", $name, $url, $jql, $gatheredAt, $docdirVersion, $contentHash }' \
    > "$tmp/manifest.json"
  rm -rf "$dir"
  mv "$tmp" "$dir"
}

# gathers the entries of the plan (JSON list of fromConfig.gatherPlan) read from stdin
gatherPlan() {
  local entry
  jq -c '.[]' | while read -r entry; do
    gatherJiraEntry \
      "$(jq -r .dir <<<"$entry")" \
      "$(jq -r .name <<<"$entry")" \
      "$(jq -r .url <<<"$entry")" \
      "$(jq -r .jql <<<"$entry")"
  done
}

gather() {
  local config=docdir.toml
  while [ $# -gt 0 ]; do
    case "$1" in
      --config) config=${2:?--config needs a file}; shift 2 ;;
      -h | --help) usage; exit 0 ;;
      -*) echo "docdir gather: unknown argument $1" >&2; usage >&2; exit 2 ;;
      *) break ;;
    esac
  done
  config=$(configFile "$config")

  local type=${1:-jira}
  [ "$type" = jira ] || fail "gather: only jira can be gathered, DOORS data is provided by an export"
  shift || true

  local plan names
  plan=$(fromConfig eval gatherPlan "$config" --json)
  names=$(jq -c -n '$ARGS.positional' --args "$@")
  local unknown
  unknown=$(jq -r --argjson names "$names" '$names - map(.name) | join(", ")' <<<"$plan")
  [ -z "$unknown" ] || fail "gather: no [[jira]] $unknown in $config"
  jq --argjson names "$names" 'map(select($names == [] or (.name | IN($names[]))))' <<<"$plan" \
    | gatherPlan
}

build() {
  local config=docdir.toml out=dist mode=
  while [ $# -gt 0 ]; do
    case "$1" in
      --config) config=${2:?--config needs a file}; shift 2 ;;
      --out) out=${2:?--out needs a directory}; shift 2 ;;
      --cache-mode) mode=${2:?--cache-mode needs a mode}; shift 2 ;;
      --) shift; break ;;
      -h | --help) usage; exit 0 ;;
      *) echo "docdir build: unknown argument $1" >&2; usage >&2; exit 2 ;;
    esac
  done
  config=$(configFile "$config")

  [ -n "$mode" ] || mode=$(fromConfig eval cache.mode "$config" --raw)
  local plan entry
  case "$mode" in
    offline) ;;
    refresh-missing)
      plan=$(fromConfig eval gatherPlan "$config" --json)
      jq -c '.[]' <<<"$plan" | while read -r entry; do
        [ -e "$(jq -r .dir <<<"$entry")" ] || echo "$entry"
      done | jq -s . | gatherPlan
      ;;
    refresh) fromConfig eval gatherPlan "$config" --json | gatherPlan ;;
    *) fail "build: unknown cache mode $mode, use offline, refresh-missing or refresh" ;;
  esac

  local result
  result=$(fromConfig build dist "$config" --no-link --print-out-paths "$@")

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
  gather) shift; gather "$@" ;;
  gather-jira-entry) shift; gatherJiraEntry "$@" ;;
  -h | --help) usage ;;
  *) usage >&2; exit 2 ;;
esac
