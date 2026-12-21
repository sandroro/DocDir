#!/usr/bin/env bash
# The Docker image of the action, see doc/DD, chapter CI Systems
# usage: action/image.sh ACTION_PATH
# ACTION_PATH: directory of the action, <runner>/_actions/<owner>/<repository>/<ref> for uses: <owner>/<repository>@<ref>
# prints ghcr.io/<owner>/<repository>:<tag>, the tag of the image published for the ref
set -euo pipefail

path=${1:?usage: image.sh ACTION_PATH}
case "$path" in
  */_actions/*/*/?*) ;;
  *)
    echo "docdir: the action is not used from a repository and ref, set the input image" >&2
    exit 1
    ;;
esac
rest=${path#*/_actions/}
owner=${rest%%/*}
rest=${rest#*/}
repository=${rest%%/*}
ref=${rest#*/}

# a commit: the image of each published commit, a tag or branch: the image of the same name
if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
  tag=sha-$ref
else
  tag=${ref//\//-}
fi
owner=${owner,,}
repository=${repository,,}
echo "ghcr.io/$owner/$repository:$tag"
