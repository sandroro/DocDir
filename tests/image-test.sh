#!/usr/bin/env bash
# docdir build in the Docker image without network, as in a CI job
# usage: tests/image-test.sh [IMAGE], default docdir:latest, run by the workflow ci
set -euo pipefail
[ -z "${DEBUG:-}" ] || set -x

image=${1:-docdir:latest}
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
# files of root, if the test fails before they are given to the owner
trap '[ -n "${KEEP:-}" ] || { docker run --rm -v "$work:/work" --entrypoint rm "$image" -rf /work/doc /work/doors; rm -rf "$work"; }' EXIT

docdir() {
  docker run --rm --network none -v "$work:/work" -w /work/doc "$image" "$@"
}

# the configuration of the tests with its cache, owned by a user as a checkout of a CI job
cp -r "$repo/tests/fixtures/config" "$work/doc"
cp -r "$repo/tests/fixtures/doors" "$work/doors"
# a text which is not built in the image, all stages of Spec are built in the container
echo "Built in the container." >> "$work/doc/docs/Spec/1_Intro/text.md"
# a Mermaid diagram, its browser runs as root and without the sandbox of Nix
mermaid="$repo/pkgs/compile-workdir"
cp -r "$mermaid/test/Mermaid" "$work/doc/docs/Spec/3_Mermaid"
# two PDFs are built in parallel
sed -i '/^src = "docs\/Index"$/{n;s/.*/outputs = ["pdf", "html"]/}' "$work/doc/docdir.toml"
grep -A 2 '^\[documents.Index\]' "$work/doc/docdir.toml" | grep -q '"pdf"'
[ "$(id -u)" != 0 ] || chown -R 1000:1000 "$work"
owner=$(stat -c %u:%g "$work/doc")

echo "help"
docdir --help | grep -q 'docdir build'

echo "build: offline from the cache"
docdir build --out dist -- --print-build-logs --max-jobs 4 2>&1 | tee "$work/build.log"
test -f "$work/doc/dist/Spec/pdf/Spec.pdf"
test -f "$work/doc/dist/Index/pdf/Index.pdf"
echo "build: the ConTeXt format is part of the image, parallel builds do not write it"
if grep -a 'make luatex format' "$work/build.log"; then
  echo "the ConTeXt format was made by a build" >&2
  exit 1
fi
grep -q 'Built in the container.' "$work/doc/dist/Spec/html/Spec.html"
grep -q DEMO-1 "$work/doc/dist/Index/html/Reqs.html"
echo "build: the plugins run in the container"
grep -q 'Added by a plugin' "$work/doc/dist/Spec/site/index.html"
objects="$work/doc/dist/Spec/html/objects"
cmp "$objects/$(sha256sum < "$repo/tests/fixtures/external-objects/logo.svg" | cut -d ' ' -f 1).svg" \
  "$repo/tests/fixtures/external-objects/logo.svg"
echo "build: the diagram is the same as in the sandbox of Nix"
cmp "$objects/$(sha256sum < "$mermaid/fixtures/Mermaid/object" | cut -d ' ' -f 1).svg" "$mermaid/fixtures/Mermaid/object"

echo "build: the outputs belong to the owner of the working directory"
if find "$work/doc" ! -user "${owner%:*}" | grep .; then
  echo "files of root in the working directory" >&2
  exit 1
fi

echo "gather: fails without network, the cache entry is unchanged"
before=$(cat "$work/doc/docdir-cache/jira/Issues/manifest.json")
if docdir gather jira Issues 2> "$work/gather.log"; then
  echo "gather without network succeeded" >&2
  exit 1
fi
grep -q 'the cache entry .* is unchanged' "$work/gather.log"
test "$(cat "$work/doc/docdir-cache/jira/Issues/manifest.json")" = "$before"
