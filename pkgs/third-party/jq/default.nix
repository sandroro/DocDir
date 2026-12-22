# jq of nixpkgs with the DocDir builtins @sha256 and tojson2 and basic.jq.
{ jq
, openssl
, tzdata
}:
jq.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    ./sha256-1.8.patch
    ./pretty-1.8.patch
  ];
  postPatch = (old.postPatch or "") + ''
    cat ${./basic.jq} >> src/builtin.jq
  '';
  buildInputs = old.buildInputs ++ [ openssl ];
  # the tests of jq include the tests of the patches, the local time tests need the time zones
  doCheck = true;
  preCheck = (old.preCheck or "") + ''
    export TZDIR=${tzdata}/share/zoneinfo
  '';
})
