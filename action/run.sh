#!/usr/bin/env bash
# Runs docdir in the Docker image for the action, see action.yml and doc/DD, chapter CI Systems
# The inputs are passed as environment variables INPUT_<NAME>.
set -euo pipefail

workspace=$(realpath "${GITHUB_WORKSPACE:?}")
action=$(dirname "$(realpath "$0")")

image=${INPUT_IMAGE:-}
[ -n "$image" ] || image=$("$action/image.sh" "${ACTION_PATH:?}")
echo "docdir: image $image"

# the working directory in the container, the workspace is mounted as /work
dir=$(realpath -m "$workspace/${INPUT_WORKING_DIRECTORY:-.}")
case "$dir" in
  "$workspace" | "$workspace"/*) ;;
  *) echo "docdir: the working directory ${INPUT_WORKING_DIRECTORY} is outside of the workspace" >&2; exit 1 ;;
esac
[ -d "$dir" ] || { echo "docdir: the working directory ${INPUT_WORKING_DIRECTORY} does not exist" >&2; exit 1; }

command=${INPUT_COMMAND:-build}
args=(--config "${INPUT_CONFIG:-docdir.toml}")
case "$command" in
  build)
    args+=(--out "${INPUT_OUT:-dist}")
    [ -z "${INPUT_CACHE_MODE:-}" ] || args+=(--cache-mode "$INPUT_CACHE_MODE")
    ;;
  gather) ;;
  *) echo "docdir: unknown command $command, use build or gather" >&2; exit 1 ;;
esac
# further arguments, separated by whitespace
read -r -a more <<< "${INPUT_ARGS:-}"
args+=("${more[@]}")

docker=(docker run --rm -v "$workspace:/work" -w "/work${dir#"$workspace"}")
# the credentials are readable by the container only while it runs
if [ -n "${INPUT_NETRC:-}" ]; then
  netrc=$(umask 077 && mktemp "${RUNNER_TEMP:-/tmp}/docdir-netrc.XXXXXX")
  trap 'rm -f "$netrc"' EXIT
  printf '%s\n' "$INPUT_NETRC" > "$netrc"
  docker+=(-v "$netrc:/root/.netrc:ro")
fi

"${docker[@]}" "$image" "$command" "${args[@]}"

if [ "$command" = build ] && [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "out=$(realpath -m --relative-to="$workspace" "$dir/${INPUT_OUT:-dist}")" >> "$GITHUB_OUTPUT"
fi
