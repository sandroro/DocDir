{ runCommand
, html-tidy
, jq
, saxon
, xml2json
}: input: runCommand "dd-metric-${input.dname}"
{
  nativeBuildInputs = [
    html-tidy
    jq
    saxon
    xml2json
  ];
  meta.schedulingPriority = input.meta.schedulingPriority - 1;
} ''
  cd ${./.}
  bash metric "${input}/fragment.full.xml" "$out"
''
