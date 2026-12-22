#!/usr/bin/env bash
# Measures the stages of documents: each stage is built again (nix build --rebuild).
# The stages record their run times in nix-support, their outputs differ therefore.
# usage: tests/bench.sh [DOC...], DOC e.g. examples.WorkingDir (default) or DD
set -eu
set -o pipefail

docs=("$@")
if [ ${#docs[@]} -eq 0 ]; then
  docs=(examples.WorkingDir)
fi
system=$(nix eval --raw --impure --expr builtins.currentSystem)
log=$(mktemp)
trap 'rm -f "$log"' EXIT

printf '%-22s %-14s %8s\n' document stage seconds
for doc in "${docs[@]}"; do
  attr=".#legacyPackages.$system.docdir.doc.$doc"
  # build everything first, the measurement only rebuilds
  nix build --no-link "$attr.pdf" "$attr.html" 2> /dev/null
  drvs=$(nix-store -qR "$(nix eval --raw "$attr.pdf.drvPath" 2> /dev/null)" "$(nix eval --raw "$attr.html.drvPath" 2> /dev/null)" \
    | grep -E -- '-dd-[A-Za-z0-9-]+\.drv$' | grep -v inputDerivation)
  total=0
  for drv in $drvs; do
    stage=${drv#*-dd-}
    stage=${stage%.drv}
    start=$(date +%s.%N)
    if ! nix build --no-link --rebuild "$drv^*" 2> "$log"; then
      grep -q 'may not be deterministic' "$log" || { cat "$log" >&2; exit 1; }
    fi
    seconds=$(echo "$(date +%s.%N) - $start" | bc)
    total=$(echo "$total + $seconds" | bc)
    printf '%-22s %-14s %8.1f\n' "$doc" "${stage%-*}" "$seconds"
  done
  printf '%-22s %-14s %8.1f\n' "$doc" total "$total"
done
