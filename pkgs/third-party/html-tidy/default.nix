{ html-tidy
, lib
}: html-tidy.overrideAttrs (super: {
  patches = lib.toList (super.patches or [ ]) ++ [
    ./avoid-clearing-empty-tbody.patch
    ./avoid-newline.patch
  ];
  postPatch = (super.postPatch or "") + ''
    # needed for avoid-newline.patch since version 5.8.0
    sed -i src/pprint.c \
      -e 's,static void TY_(PFlushLineSmart,void TY_(PFlushLineSmart,'
    # declare it, newer compilers reject implicit declarations
    sed -i src/pprint.h \
      -e '/ TY_(PFlushLine)(/a TY_PRIVATE void TY_(PFlushLineSmart)( TidyDocImpl* doc, uint indent );'
  '';
})
