{ texlive, lib }:
(texlive.combine {
  inherit (texlive) collection-context;
  # without documentation, the default also adds the documentation of packages with man pages
  pkgFilter = pkg: pkg.tlType == "run" || pkg.tlType == "bin" || pkg.pname == "core";
}).overrideAttrs (old: {
  # Patch ConTeXt sources.
  # The files are looked up in TEXMFDIST, a separate read-only store path.
  # Patched copies are placed in TEXMFLOCAL instead, which precedes TEXMFDIST.
  # Both MkIV (mkiv/*.lua) and LMTX (mkxl/*.lmt) are patched, depending on what is installed.
  postBuild = old.postBuild + ''
    MY_DIST=$("$out"/bin/kpsewhich -var-value=TEXMFDIST)/tex/context/base
    MY_LOCAL=$("$out"/bin/kpsewhich -var-value=TEXMFLOCAL)/tex/context/base
    for f in mkiv/typo-brk.lua mkiv/tabl-xtb.lua mkxl/typo-brk.lmt mkxl/tabl-xtb.lmt; do
      if [ -e "$MY_DIST/$f" ]; then
        install -D -m 644 "$MY_DIST/$f" "$MY_LOCAL/$f"
      fi
    done
    cd "$MY_LOCAL"

    # breaks do not work in case of a number tail: ABC-123
    for f in */typo-brk.*; do
      sed -i "$f" \
        -e 's/^local is_letter\( *\)= characters\.is_letter$/local is_letter\1= characters.is_character/'
      grep -q '^local is_letter *= characters\.is_character$' "$f"
    done

    # do not consider non-vertical spans for table splitting
    # (not fully reverse engineered, but produces the desired effect)
    for f in */tabl-xtb.*; do
      sed -i "$f" \
        -e 's/^\( *\)rows\[ry\]\[cx\]\.span = true$/&\n\1rows[ry][cx].vspan = ny > 1/' \
        -e 's/^\( *\)hasspan = drc\.span$/\1hasspan = drc.span and drc.vspan/'
      grep -q 'rows\[ry\]\[cx\]\.vspan = ny > 1$' "$f"
      grep -q 'hasspan = drc\.span and drc\.vspan$' "$f"
    done

    # update ConTeXt file databases
    cd "$out"
    HOME="$TMPDIR" "$out"/bin/mtxrun --generate > /dev/null
    if [ -x "$out"/bin/luametatex ]; then
      HOME="$TMPDIR" "$out"/bin/context --luatex --generate > /dev/null
    fi
  '';

  meta = {
    license = with lib.licenses; [ bsd2 bsd3 cc-by-sa-40 gpl1Only ];
    desciption = "Texlive ConTeXt";
  };
})
