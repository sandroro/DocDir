{ lib
, runCommandLocal
, writeShellScript
, libxml2
, poppler_utils
, findutils
, diffutils
, gnused
}:
let
  # store paths differ between builds, keep the name only
  # git does not keep empty directories
  normalize = ''
    find . -type f -print0 \
    | xargs -0 -r sed -i -E 's,/nix/store/[a-z0-9]{32}-,/nix/store/HASH-,g'
    find . -mindepth 1 -type d -empty -delete
  '';
in
rec {
  # Collect the output of a build into a directory with text files only,
  # comparable with diff and reviewable in a pull request.
  xml = file: dest: ''
    mkdir -p "$(dirname '${dest}')"
    xmllint --format '${file}' > '${dest}'
  '';

  html = dir: dest: ''
    mkdir -p '${dest}'
    for f in '${dir}'/*.html; do
      cp "$f" '${dest}'/
    done
  '';

  pdf = dir: dest: ''
    mkdir -p '${dest}'
    for f in '${dir}'/*.pdf; do
      pdfinfo "$f" | grep '^Pages:' > '${dest}'/"$(basename "$f" .pdf)".pages
      pdftotext -layout "$f" '${dest}'/"$(basename "$f" .pdf)".txt
    done
  '';

  tree = dir: dest: ''
    mkdir -p '${dest}'
    cp -r --no-preserve=mode --dereference -t '${dest}' '${dir}'/.
    rm -rf '${dest}'/nix-support
  '';

  # name: name of the test, the expected output is ./golden/<name>
  # collect: shell script, writing the output to the current directory
  mkTest = { name, collect }:
    let
      expected = ./golden + "/${name}";
      actual = runCommandLocal "golden-${name}-actual"
        { nativeBuildInputs = [ libxml2 poppler_utils findutils gnused ]; }
        ''
          mkdir -p "$out"
          cd "$out"
          ${collect}
          ${normalize}
        '';
    in
    runCommandLocal "golden-${name}"
      {
        nativeBuildInputs = [ diffutils ];
        passthru = { inherit actual; goldenName = name; };
      }
      (if builtins.pathExists expected then ''
        if ! diff -ru --no-dereference ${expected} ${actual}; then
          echo "golden test ${name}: output differs from tests/golden/${name}"
          echo "if the change is intended, update the golden files: nix run .#update-golden"
          exit 1
        fi
        touch "$out"
      '' else ''
        echo "golden test ${name}: tests/golden/${name} does not exist"
        echo "create the golden files: nix run .#update-golden"
        exit 1
      '');

  # Writes the actual output of all golden tests to tests/golden.
  # Run from the repository root.
  updateScript = tests: writeShellScript "update-golden" ''
    set -eu
    if [ ! -f flake.nix ] || [ ! -d tests ]; then
      >&2 echo "run update-golden from the root of the DocDir repository"
      exit 1
    fi
    mkdir -p tests/golden
    ${lib.concatMapStrings (t: ''
      echo "update tests/golden/${t.goldenName}"
      rm -rf 'tests/golden/${t.goldenName}'
      cp -r --no-preserve=mode '${t.actual}' 'tests/golden/${t.goldenName}'
    '') tests}
  '';
}
