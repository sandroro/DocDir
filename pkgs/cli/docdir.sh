# DocDir command line, see doc/DD/85_Cnfg
# DOCDIR_FLAKE: flake reference of DocDir, set by the package
# DOCDIR_VERSION: version of DocDir, written to the manifest of a cache entry

usage() {
  cat <<EOF
Usage: docdir build [--config FILE] [--out DIR] [--cache-mode MODE] [-- NIX-ARGS...]
       docdir gather [--config FILE] [jira [NAME...] | external-objects]
       docdir interface [--config FILE] [--out DIR] [--stage STAGE]
       docdir gather-jira-entry DIR NAME URL JQL

build      Builds the documents of a docdir.toml and copies the outputs to DIR/<document>/<output>/.
           Before, the cache is filled according to MODE.
gather     Downloads the [[jira]] sources of a docdir.toml into the cache, all or the given ones,
           or the external objects referenced by the documents.
interface  Writes the input of a plugin to DIR/<document>/ and its schema to DIR/<document>/schema/,
           for the development of plugins.
gather-jira-entry
           Downloads the issues of JQL from the Jira server URL into the cache entry DIR.

  --config FILE      configuration, default: docdir.toml
  --out DIR          output directory, default: dist, of interface: docdir-interface
  --cache-mode MODE  offline, refresh-missing or refresh, default: cache.mode of the configuration
  --stage STAGE      full, prep1, prep2, prep3 or prep4, default: prep4
  NIX-ARGS           passed to nix build, e.g. --print-build-logs

Credentials are read from the netrc file NETRC, default: ~/.netrc.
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

# the external objects of all documents: <dir>/<document>.json, <dir>/objects/<sha256> and manifest.json
# the directory is replaced after a successful download only
gatherExternalObjects() {
  local config=$1 links dir tmp
  links=$(fromConfig build extLinks "$config" --no-link --print-out-paths)
  dir=$(fromConfig eval externalObjects.dir "$config" --raw)
  mkdir -p "$(dirname "$dir")"
  tmp=$(mktemp -d "$dir.tmp.XXXXXX")
  echo "docdir gather: external objects" >&2
  # each URL once, documents may reference the same objects
  if ! jq 'unique_by(.url)' "$links" | nix-prefetch-urls > "$tmp/downloads.json"; then
    rm -rf "$tmp"
    fail "gather external objects failed, $dir is unchanged"
  fi
  jq -n --slurpfile links "$links" --slurpfile downloads "$tmp/downloads.json" '
      ($downloads[0] | map({ key: .url, value: del(.name, .dname, .ref, .url) }) | from_entries) as $byUrl
    | $links[0] | map(. + $byUrl[.url])' > "$tmp/objects.json"
  rm "$tmp/downloads.json"
  # one file per document as written by the NixOS service gather-external-objects
  local dname
  jq -r 'map(.dname) | unique | .[]' "$tmp/objects.json" | while read -r dname; do
    jq -c --arg dname "$dname" 'map(select(.dname == $dname) | del(.file))' "$tmp/objects.json" > "$tmp/$dname.json"
  done
  mkdir "$tmp/objects"
  local entry
  jq -c 'map(select(.sha256)) | unique_by(.sha256) | .[]' "$tmp/objects.json" | while read -r entry; do
    cp --no-preserve=mode "$(jq -r .file <<<"$entry")" "$tmp/objects/$(jq -r .sha256 <<<"$entry")"
  done
  jq -r '.[] | select(.error) | "docdir gather: \(.url) failed"' "$tmp/objects.json" >&2
  rm "$tmp/objects.json"
  local hash
  hash=$(cd "$tmp" && find . -type f ! -name manifest.json -print0 \
    | sort -z | xargs -0 -r sha256sum | sha256sum | cut -d ' ' -f 1)
  jq -n \
    --arg gatheredAt "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg docdirVersion "${DOCDIR_VERSION:-unknown}" \
    --arg contentHash "sha256:$hash" \
    '{ source: "external-objects", $gatheredAt, $docdirVersion, $contentHash }' \
    > "$tmp/manifest.json"
  rm -rf "$dir"
  mv "$tmp" "$dir"
}

# true if an external object referenced by a document is not in the cache
externalObjectsMissing() {
  local config=$1 links dir link dname sha256
  links=$(fromConfig build extLinks "$config" --no-link --print-out-paths)
  dir=$(fromConfig eval externalObjects.dir "$config" --raw)
  while read -r link; do
    dname=$(jq -r .dname <<<"$link")
    [ -f "$dir/$dname.json" ] || return 0
    # an object that failed to download is in the cache as error
    sha256=$(jq -r --argjson link "$link" 'map(select(.name == $link.name)) | if . == [] then "missing" else first.sha256 // "error" end' "$dir/$dname.json")
    [ "$sha256" != missing ] || return 0
    [ "$sha256" = error ] || [ -f "$dir/objects/$sha256" ] || return 0
  done < <(jq -c '.[]' "$links")
  return 1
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
  shift || true
  case "$type" in
    jira) ;;
    external-objects) [ $# -eq 0 ] || fail "gather: external-objects takes no names"; gatherExternalObjects "$config"; return ;;
    *) fail "gather: $type cannot be gathered, use jira or external-objects, DOORS data is provided by an export" ;;
  esac

  local plan names
  plan=$(fromConfig eval gatherPlan "$config" --json)
  names=$(jq -c -n '$ARGS.positional' --args "$@")
  local unknown
  unknown=$(jq -r --argjson names "$names" '$names - map(.name) | join(", ")' <<<"$plan")
  [ -z "$unknown" ] || fail "gather: no [[jira]] $unknown in $config"
  jq --argjson names "$names" 'map(select($names == [] or (.name | IN($names[]))))' <<<"$plan" \
    | gatherPlan
}

# copies the directories of the documents, those of earlier builds of the same documents are replaced
copyDocuments() {
  local result=$1 out=$2 doc
  mkdir -p "$out"
  for doc in "$result"/*; do
    rm -rf "${out:?}/$(basename "$doc")"
    cp -r --no-preserve=mode "$doc" "$out"/
  done
  echo "$out"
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
  # external objects after the sources, the documents reference them
  if [ "$mode" != offline ] && [ "$(fromConfig eval externalObjects.enabled "$config" --json)" = true ]; then
    if [ "$mode" = refresh ] || externalObjectsMissing "$config"; then
      gatherExternalObjects "$config"
    fi
  fi

  local result
  result=$(fromConfig build dist "$config" --no-link --print-out-paths "$@")

  copyDocuments "$result" "$out"
}

# the input of the plugins of a stage, see doc/DD, chapter Plugins
interface() {
  local config=docdir.toml out=docdir-interface stage=prep4
  while [ $# -gt 0 ]; do
    case "$1" in
      --config) config=${2:?--config needs a file}; shift 2 ;;
      --out) out=${2:?--out needs a directory}; shift 2 ;;
      --stage) stage=${2:?--stage needs a stage}; shift 2 ;;
      -h | --help) usage; exit 0 ;;
      *) echo "docdir interface: unknown argument $1" >&2; usage >&2; exit 2 ;;
    esac
  done
  case "$stage" in
    full | prep1 | prep2 | prep3 | prep4) ;;
    *) fail "interface: unknown stage $stage, use full, prep1, prep2, prep3 or prep4" ;;
  esac
  config=$(configFile "$config")
  local result
  result=$(fromConfig build "interfaces.$stage" "$config" --no-link --print-out-paths)
  copyDocuments "$result" "$out"
}

case "${1:-}" in
  build) shift; build "$@" ;;
  gather) shift; gather "$@" ;;
  interface) shift; interface "$@" ;;
  gather-jira-entry) shift; gatherJiraEntry "$@" ;;
  -h | --help) usage ;;
  *) usage >&2; exit 2 ;;
esac
