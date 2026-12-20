#!/usr/bin/env bash
# docdir build and docdir gather as in a document repository, with a local Jira (tests/jira-mock.py)
# needs nix and python3, run by the workflow ci
set -euo pipefail
[ -z "${DEBUG:-}" ] || set -x

repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'kill "$mock" 2> /dev/null; [ -n "${KEEP:-}" ] || rm -rf "$work"' EXIT
export no_proxy=127.0.0.1 NO_PROXY=127.0.0.1

docdir() {
  nix --extra-experimental-features "nix-command flakes" run "$repo#docdir" -- "$@"
}
requests() {
  grep -c /rest/api/2/search "$work/requests.log" || true
}

# the configuration of the tests with an empty cache and the local Jira
cp -r "$repo/tests/fixtures/config" "$work/doc"
cp -r "$repo/tests/fixtures/doors" "$work/doors"
cd "$work/doc"
rm -rf docdir-cache
sed -i 's|https://jira.example.com|http://127.0.0.1:8080|' docdir.toml

python3 "$repo/tests/jira-mock.py" 8080 reader secret-password-1234 "$repo/tests/fixtures/jira" "$work/requests.log" &
mock=$!
python3 -c 'import socket, time
for i in range(100):
    try: socket.create_connection(("127.0.0.1", 8080)).close(); break
    except OSError: time.sleep(0.1)'
echo "machine 127.0.0.1 login reader password secret-password-1234" > "$work/netrc"
export NETRC=$work/netrc

echo "offline: a missing cache entry stops the build"
if docdir build --out dist 2> "$work/offline.log"; then
  echo "build without cache entry succeeded" >&2
  exit 1
fi
grep -q 'docdir gather jira Issues' "$work/offline.log"

echo "refresh-missing: the missing entry is downloaded"
docdir build --cache-mode refresh-missing --out dist -- --print-build-logs
test -f docdir-cache/jira/Issues/manifest.json
test -f dist/Spec/pdf/Spec.pdf
grep -q DEMO-1 dist/Index/html/Reqs.html
test "$(requests)" = 2

echo "refresh-missing: an existing entry is used"
docdir build --cache-mode refresh-missing --out dist
test "$(requests)" = 2

echo "gather: the entry is downloaded again"
docdir gather jira Issues
test "$(requests)" = 4

echo "gather: unknown source"
if docdir gather jira Missing 2> "$work/missing.log"; then
  echo "gather of an unknown source succeeded" >&2
  exit 1
fi
grep -q 'no \[\[jira\]\] Missing' "$work/missing.log"

echo "credentials are neither in the cache nor in the outputs"
if grep -r secret-password docdir-cache dist; then
  exit 1
fi
