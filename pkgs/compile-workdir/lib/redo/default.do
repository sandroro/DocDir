#!/usr/bin/env bash
set -euo pipefail

test "${REDO_TRACE:-0}" = 1 && set -o xtrace

function object {
  local ext found=''
  local -a missing=()
  for ext in plantuml ditaa dot pikchr mermaid svg jpeg png pdf; do
    if [ -f "$2.$ext" ]; then
      found=1
      break
    fi
    missing+=("$2.$ext")
  done

  if [ -n "$found" ]; then
    # as isFile of default.xml.do: a file which would be preferred can be added
    if [ "${IN_NIX_SHELL:-}" = "impure" ] && [ "${#missing[@]}" -gt 0 ]; then
      redo-ifcreate "${missing[@]}"
    fi
  else
    # not there yet, a do-file of the document can create it
    ext='plantuml'
  fi
  redo-ifchange "$2.$ext"

  case "$ext" in
  plantuml)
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
    ;;
  ditaa)
    # ditaa produces svg, that are not recognizes as such by the "file" application
    # reason is the use of single quotes in attributes, we fix this to double quotes
    ditaa "$2.ditaa" - --no-shadows --svg | docdir-c14n > "$3"
    ;;
  dot)
    exec >&2
    dot -Tsvg "$2.dot" -o "$3"
    ;;
  pikchr)
    pikchr --svg-only "$2.pikchr" \
    | docdir-c14n > "$3"
    ;;
  mermaid)
    # stops at syntax errors, the stylesheet at content which would get lost in the PDF
    mmdc --input "$2.mermaid" --output - --outputFormat svg \
    | xsltproc "$DOCDIR_COMPILE_WORKDIR_LIB"/mermaid.xslt - > "$3"
    ;;
  *)
    cp --reflink=auto "$2.$ext" "$3"
    ;;
  esac
}

tgt="${2##*/}"
# needed to suppress error output for line 5
test "$tgt" != 'object.plantuml'
"$tgt" "$@"
