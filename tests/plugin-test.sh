#!/usr/bin/env bash
# the example plugin examples/vue-site in a document repository, needs nix, npm and jq, run by the workflow ci
set -euo pipefail
[ -z "${DEBUG:-}" ] || set -x

repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap '[ -n "${KEEP:-}" ] || rm -rf "$work"' EXIT

docdir() {
  nix --extra-experimental-features "nix-command flakes" run "$repo#docdir" -- "$@"
}

mkdir -p "$work/plugins"
cp -r "$repo/doc/DD" "$work/DD"
cp -r "$repo/examples/vue-site" "$work/plugins/vue-site"
cd "$work"
cat > docdir.toml <<EOF
[[plugins]]
name = "site"
path = "plugins/vue-site"
command = ["node", "build.mjs"]

[document]
src = "DD"
outputs = ["site"]

[document.site]
title = "Vue Example"
EOF
npm ci --prefix plugins/vue-site --no-audit --no-fund

echo "build: the website contains the document and its objects"
docdir build --out dist -- --print-build-logs
site=dist/DD/site
test -f "$site/index.html"
grep -q 'Vue Example' "$site"/assets/*.js
grep -q 'Automatic labeling of text links' "$site"/assets/*.js
objects=$(grep -ohE 'objects/[0-9a-f]{64}\.[a-z]+' "$site"/assets/*.js | sort -u)
test -n "$objects"
while read -r object; do test -f "$site/$object"; done <<< "$objects"

echo "interface: the input of the plugin with its schema"
docdir interface --out docdir-interface
test -f docdir-interface/DD/schema/interface.rng
test -d docdir-interface/DD/objects
DOCDIR_INPUT=$PWD/docdir-interface/DD node plugins/vue-site/convert.mjs
jq -e '.pages | length > 0' plugins/vue-site/generated/document.json
if docdir interface --stage pdf 2> interface.log; then
  echo "interface of an unknown stage succeeded" >&2
  exit 1
fi
grep -q 'unknown stage pdf' interface.log
echo "ok"
