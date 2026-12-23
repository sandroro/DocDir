#!/usr/bin/env bash
set -euo pipefail

test "${REDO_TRACE:-0}" = 1 && set -o xtrace

function object {
  if redo-ifchange "$2.plantuml"; then
    local optionalArgs=()

    # note: disabling shadowing failes for gantt diagrams
    if [ "$(grep -c '@startgantt' "$2.plantuml")" -eq 0 ]; then
      # disable shadowing for smother PDF usability
      optionalArgs+=('-Sshadowing=false')
    fi
    # relative inputs in plantuml in pipeline mode are based on cwd
    cd "$(dirname "$3")"
    # workaround: Plantuml starts a second SVG if a new line is followed
    #             after enduml. So we have to remove everything after enduml.
    awk 'BEGIN {end=0}; // {if (end==0) {print $0}}; /@enduml/ {end=1};' "$(basename "$2.plantuml")" \
    | plantuml -pipe -nometadata -tsvg -charset UTF-8 "${optionalArgs[@]}" \
    | xsltproc "$DOCDIR_COMPILE_WORKDIR_LIB"/delete-comments.xslt - > "$(basename "$3")"
  elif [ -f "$2.ditaa" ]; then
    redo-ifchange "$2.ditaa"
    # ditaa produces svg, that are not recognizes as such by the "file" application
    # reason is the use of single quotes in attributes, we fix this to double quotes
    ditaa "$2.ditaa" - --no-shadows --svg | docdir-c14n > "$3"
  elif [ -f "$2.dot" ]; then
    exec >&2
    redo-ifchange "$2.dot"
    dot -Tsvg "$2.dot" -o "$3"
  elif [ -f "$2.pikchr" ]; then
    redo-ifchange "$2.pikchr"
    pikchr --svg-only "$2.pikchr" \
    | docdir-c14n > "$3"
  elif [ -f "$2.mermaid" ]; then
    redo-ifchange "$2.mermaid"
    # stops at syntax errors, the stylesheet at content which would get lost in the PDF
    mmdc --input "$2.mermaid" --output - --outputFormat svg \
    | xsltproc "$DOCDIR_COMPILE_WORKDIR_LIB"/mermaid.xslt - > "$3"
  elif [ -f "$2.svg" ]; then
    cp --reflink=auto "$2.svg" "$3"
  elif [ -f "$2.jpeg" ]; then
    cp --reflink=auto "$2.jpeg" "$3"
  elif [ -f "$2.png" ]; then
    cp --reflink=auto "$2.png" "$3"
  elif [ -f "$2.pdf" ]; then
    cp --reflink=auto "$2.pdf" "$3"
  else
    exit 1
  fi
}

tgt="${2##*/}"
# needed to suppress error output for line 5
test "$tgt" != 'object.plantuml'
"$tgt" "$@"
