#!/usr/bin/env bash
# pkgs/docker-image/push.sh against a local registry which holds an uncompressed image of the same content,
# as ghcr.io holds the first published image, run by the workflow ci
# usage: tests/image-push-test.sh REGISTRY, e.g. localhost:5000, a registry without TLS and login
# needs docdir:latest in the Docker daemon and skopeo (SKOPEO)
set -euo pipefail
[ -z "${DEBUG:-}" ] || set -x

registry=${1:?usage: image-push-test.sh REGISTRY}
repo=$(cd "$(dirname "$0")/.." && pwd)
repository=$registry/sandroro/docdir
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "image-push-test: $*" >&2
  exit 1
}

# the registry without TLS for skopeo, docker allows localhost without TLS
cat > "$tmp/registries.conf" <<CONF
[[registry]]
location = "$registry"
insecure = true
CONF
export CONTAINERS_REGISTRIES_CONF=$tmp/registries.conf

manifest() {
  curl -fsS -H "Accept: application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.v2+json" \
    "http://$registry/v2/sandroro/docdir/manifests/$1"
}

echo "uncompressed image of the same content, as docker push uploads it"
docker tag docdir:latest "$repository:old"
docker push -q "$repository:old" > /dev/null
manifest old > "$tmp/old.json"
jq -r '.layers[].digest' "$tmp/old.json" | sort > "$tmp/old-layers"
old_size=$(jq '[.layers[].size] | add' "$tmp/old.json")

check() {
  local tag=$1 size
  manifest "$tag" > "$tmp/$tag.json" || fail "no tag $tag"
  jq -e '[.layers[].mediaType] | all(endswith("gzip"))' "$tmp/$tag.json" > /dev/null || fail "$tag has uncompressed layers"
  if jq -r '.layers[].digest' "$tmp/$tag.json" | sort | comm -12 - "$tmp/old-layers" | grep -q .; then
    fail "$tag reuses uncompressed layers"
  fi
  size=$(jq '[.layers[].size] | add' "$tmp/$tag.json")
  [ "$((size * 2))" -lt "$old_size" ] || fail "$tag has $size bytes, uncompressed $old_size"
  echo "$tag: $((size / 1048576)) MiB, uncompressed $((old_size / 1048576)) MiB"
}

echo "push: branch main"
"$repo/pkgs/docker-image/push.sh" "$repository" branch main 0123abc > "$tmp/pushed"
diff <(printf '%s\n' "$repository:sha-0123abc" "$repository:main") "$tmp/pushed" || fail "tags of main"
check sha-0123abc
check main

echo "push: tag v1.2.3"
DIGEST_FILE=$tmp/digest "$repo/pkgs/docker-image/push.sh" "$repository" tag v1.2.3 4567def > "$tmp/pushed"
diff <(printf '%s\n' "$repository:sha-4567def" "$repository:v1.2.3" "$repository:v1") "$tmp/pushed" || fail "tags of v1.2.3"
check v1.2.3
check v1
# the digest belongs to the image of every tag
for tag in sha-4567def v1.2.3 v1; do
  [ "sha256:$(manifest "$tag" | sha256sum | cut -d' ' -f1)" = "$(cat "$tmp/digest")" ] || fail "digest of $tag"
done

echo "pull: the published image runs"
docker pull -q "$repository:v1" > /dev/null
docker run --rm --network none "$repository:v1" --help | grep -q 'docdir build'
docker image rm -f "$repository:v1" "$repository:old" > /dev/null
