#!/usr/bin/env bash
# action/image.sh and action/run.sh with a docker which prints its arguments, run by the check action
# usage: tests/action-test.sh ACTION_DIR
set -euo pipefail

action=$(realpath "${1:?usage: action-test.sh ACTION_DIR}")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "action-test: $*" >&2
  exit 1
}

echo "image: the image published for the ref of the action"
image() {
  local got
  got=$("$action/image.sh" "$1") || fail "image.sh $1 failed"
  [ "$got" = "$2" ] || fail "image.sh $1: $got, expected $2"
}
runner=/home/runner/work/_actions
image "$runner/sandroro/DocDir/v1" ghcr.io/sandroro/docdir:v1
image "$runner/sandroro/DocDir/v1.2.3" ghcr.io/sandroro/docdir:v1.2.3
image "$runner/sandroro/DocDir/main" ghcr.io/sandroro/docdir:main
image "$runner/sandroro/DocDir/feature/ci-action" ghcr.io/sandroro/docdir:feature-ci-action
image "$runner/Other/DocDir/0123456789abcdef0123456789abcdef01234567" \
  ghcr.io/other/docdir:sha-0123456789abcdef0123456789abcdef01234567
if "$action/image.sh" /home/runner/work/DocDir/DocDir 2> "$tmp/err"; then
  fail "image.sh accepted a checkout"
fi
grep -q 'set the input image' "$tmp/err"

# docker writes its arguments, one per line, and the netrc file
mkdir "$tmp/bin"
printf '#!%s\n' "$BASH" > "$tmp/bin/docker"
cat >> "$tmp/bin/docker" <<'DOCKER'
printf '%s\n' "$@" > "$DOCKER_ARGS"
for a in "$@"; do
  case "$a" in *:/root/.netrc:ro) cp "${a%%:*}" "$DOCKER_NETRC" ;; esac
done
DOCKER
chmod +x "$tmp/bin/docker"

workspace=$tmp/workspace
mkdir -p "$workspace/doc" "$tmp/runner"
run() {
  env -i PATH="$tmp/bin:$PATH" GITHUB_WORKSPACE="$workspace" RUNNER_TEMP="$tmp/runner" \
    GITHUB_OUTPUT="$tmp/output" DOCKER_ARGS="$tmp/args" DOCKER_NETRC="$tmp/netrc" \
    ACTION_PATH=/home/runner/work/_actions/sandroro/DocDir/v1 "$@" "$action/run.sh"
}
expect() {
  printf '%s\n' "$@" > "$tmp/expected"
  diff "$tmp/expected" "$tmp/args" || fail "unexpected docker arguments"
}

echo "run: build with the defaults"
: > "$tmp/output"
run
expect run --rm -v "$workspace:/work" -w /work ghcr.io/sandroro/docdir:v1 build --config docdir.toml --out dist
grep -qx 'out=dist' "$tmp/output" || fail "output out: $(cat "$tmp/output")"

echo "run: build with all inputs"
: > "$tmp/output"
run INPUT_IMAGE=docdir:latest INPUT_WORKING_DIRECTORY=doc INPUT_CONFIG=ci.toml INPUT_OUT=../public \
  INPUT_CACHE_MODE=refresh INPUT_ARGS="-- --print-build-logs" INPUT_NETRC="machine jira.example.com login a password b"
netrc=$(grep -o '^[^:]*docdir-netrc[^:]*' "$tmp/args") || fail "no netrc mounted"
expect run --rm -v "$workspace:/work" -w /work/doc -v "$netrc:/root/.netrc:ro" docdir:latest \
  build --config ci.toml --out ../public --cache-mode refresh -- --print-build-logs
grep -qx 'machine jira.example.com login a password b' "$tmp/netrc" || fail "netrc content"
[ ! -e "$netrc" ] || fail "the netrc file is not removed"
grep -qx 'out=public' "$tmp/output" || fail "output out: $(cat "$tmp/output")"

echo "run: gather"
: > "$tmp/output"
run INPUT_COMMAND=gather INPUT_ARGS="jira Issues"
expect run --rm -v "$workspace:/work" -w /work ghcr.io/sandroro/docdir:v1 gather --config docdir.toml jira Issues
[ ! -s "$tmp/output" ] || fail "gather has an output"

echo "run: invalid inputs"
for inputs in INPUT_WORKING_DIRECTORY=.. INPUT_WORKING_DIRECTORY=missing INPUT_COMMAND=import; do
  if run "$inputs" 2> "$tmp/err"; then
    fail "run.sh accepted $inputs"
  fi
done
