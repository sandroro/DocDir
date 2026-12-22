{ unrtf }:
unrtf.overrideAttrs (o: {
  patches = (o.patches or [ ]) ++ [
    ./0001-Preserve-multiple-spaces.patch
    ./fix_tab.patch
  ];
})
