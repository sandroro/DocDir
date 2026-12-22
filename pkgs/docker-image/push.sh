#!/usr/bin/env bash
# Publishes the image docdir:latest of the Docker daemon, run by the workflow image, tested by tests/image-push-test.sh
# usage: push.sh REPOSITORY REF_TYPE REF_NAME COMMIT, prints the pushed images
# branch main: sha-<commit>, main; tag vX.Y.Z: sha-<commit>, vX.Y.Z, vX
# SKOPEO: skopeo binary, default skopeo; the registry login is done before
# DIGEST_FILE: file for the digest of the image, e.g. for its attestation
set -euo pipefail

repository=${1:?usage: push.sh REPOSITORY REF_TYPE REF_NAME COMMIT}
ref_type=${2:?} ref_name=${3:?} commit=${4:?}
skopeo=${SKOPEO:-skopeo}

tags=("sha-$commit")
if [ "$ref_type" = tag ]; then
  tags+=("$ref_name" "${ref_name%%.*}")
else
  tags+=("${ref_name//\//-}")
fi

oci=$(mktemp -d)
trap 'rm -rf "$oci"' EXIT
# no signatures to verify, the source is the image built and tested before
# compressed before the upload: a registry with uncompressed layers of the same content,
# e.g. of an image pushed by docker push, would be reused for the uncompressed layers of the Docker daemon
"$skopeo" --insecure-policy copy --dest-compress-format gzip docker-daemon:docdir:latest "oci:$oci:latest" >&2
"$skopeo" --insecure-policy copy --dest-compress-format gzip --dest-force-compress-format \
  --digestfile "$oci/digest" "oci:$oci:latest" "docker://$repository:${tags[0]}" >&2
for tag in "${tags[@]:1}"; do
  "$skopeo" --insecure-policy copy "docker://$repository@$(cat "$oci/digest")" "docker://$repository:$tag" >&2
done
[ -z "${DIGEST_FILE:-}" ] || cp "$oci/digest" "$DIGEST_FILE"
printf '%s\n' "${tags[@]/#/$repository:}"
