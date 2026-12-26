{ lib
, runCommand
, runCommandLocal
, core
, transform-full
, jing-trang
, jre
, rnv
, saxon
, libxml2
, libxslt
, nodejs
, python3
, jq
}:

# Stages running the code of a plugin, see doc/DD/85_Cnfg/10_Plgn
let
  jing = jing-trang.override { jre_headless = jre; };
in
rec {
  # increased if plugins have to be adapted, new optional elements do not increase it
  interfaceVersion = "1";

  # stages whose output is the input of a plugin
  interfaceStages = [ "full" "prep1" "prep2" "prep3" "prep4" ];

  # The schema of the fragment.full.xml of a stage as directory without references to other files:
  # interface.rnc with its includes and the same schema as one file, interface.rng
  interface = stage: schemas:
    let
      parsed = lib.elem stage [ "prep2" "prep3" "prep4" ];
      base = if parsed then ./interface-prep.rnc else ./interface-full.rnc;
      # the relations are parsed by prep2, interface-prep.rnc describes them
      others = lib.remove transform-full.prep1Schema schemas;
      hasPrep1 = lib.elem transform-full.prep1Schema schemas;
      copied = lib.imap0 (i: s: { from = s; to = "schemas/${toString i}.rnc"; }) others;
    in
    runCommandLocal "docdir-interface-${stage}" { nativeBuildInputs = [ jing ]; } ''
      mkdir -p "$out/schemas"
      cp -r --no-preserve=mode ${core}/lib/docdir-core "$out/core"
      rm "$out"/core/*.bash
      cp ${base} "$out/base.rnc"
      cp ${./interface-prep4.rnc} "$out/prep4.rnc"
      cp ${transform-full.prep1Schema} "$out/prep1.rnc"
      ${lib.concatMapStrings (c: ''
        cp ${c.from} "$out/${c.to}"
      '') copied}
      cat > "$out/interface.rnc" <<EOF
      # Interface ${interfaceVersion} of DocDir, stage ${stage}
      include "base.rnc"
      include "core/bib.meta.item.rnc"
      include "core/glo.meta.item.rnc"
      include "core/kdm.meta.item.rnc"
      include "core/release.meta.annotation.rnc"
      ${lib.optionalString hasPrep1 (
        if parsed then ''include "prep1.rnc" { item.relation |= notAllowed }''
        else ''include "prep1.rnc"'')}
      ${lib.optionalString (stage == "prep4") ''include "prep4.rnc"''}
      ${lib.concatMapStringsSep "\n" (c: ''include "${c.to}"'') copied}
      EOF
      jing -cs "$out/interface.rnc" > "$out/interface.rng"
    '';

  # Runs the command of a plugin with the output of a stage.
  #
  # src: output of the stage
  # stage: name of the stage
  # name, path, command: the plugin
  # options: written as JSON for the plugin
  # transform: the output replaces the output of the stage
  mkDerivation =
    { src
    , stage
    , name
    , path
    , command
    , options ? { }
    , transform ? false
    }:
    runCommand "dd-plugin-${name}-${src.dname}"
      {
        inherit (src) dname schemas;
        meta.schedulingPriority = src.meta.schedulingPriority - 1;
        # tools provided for plugins and used below, the same for all plugins:
        # the Docker image contains them
        nativeBuildInputs = [ nodejs python3 saxon jq libxml2 libxslt rnv ];
        options = builtins.toJSON options;
        passAsFile = [ "options" ];

        DOCDIR_INTERFACE = interfaceVersion;
        DOCDIR_STAGE = stage;
        DOCDIR_DOCUMENT = src.dname;
        DOCDIR_INPUT = "${src}";
        DOCDIR_SCHEMA = interface stage src.schemas;
      } (''
      export HOME=$TMPDIR
      export DOCDIR_OUT=$out
      export DOCDIR_OPTIONS=$PWD/options.json
      cp "$optionsPath" "$DOCDIR_OPTIONS"

      # a writable copy, the plugin may create files next to its sources
      cp -r ${path} plugin
      chmod -R u+w plugin
      patchShebangs plugin > /dev/null
      mkdir "$out"
      (cd plugin && ${lib.escapeShellArgs command})
    '' + (if transform then ''
      if [ ! -f "$out/fragment.full.xml" ]; then
        echo "docdir: the plugin ${name} is used in transforms, but did not write fragment.full.xml to DOCDIR_OUT" >&2
        exit 1
      fi
      if ! rnv -q "$DOCDIR_SCHEMA/interface.rnc" "$out/fragment.full.xml"; then
        echo "docdir: the output of the plugin ${name} does not match the schema of the stage ${stage}" >&2
        exit 1
      fi
      # the source is kept, changed items are annotated
      saxon -warnings:fatal "$out/fragment.full.xml" ${./guard.xslt} \
        input="file://$DOCDIR_INPUT/fragment.full.xml" plugin=${name} > guarded.xml
      # the next stage compares canonical XML
      ${core}/bin/docdir-c14n < guarded.xml > "$out/fragment.full.xml"
      # objects is a link in all stages, files written by the plugin are added
      if [ -d "$out/objects" ]; then
        mv "$out/objects" "$out/all-objects"
        cp -rLn --no-preserve=mode ${src}/objects/. "$out/all-objects/"
        ln -s "$out/all-objects" "$out/objects"
      else
        cp --no-dereference ${src}/objects "$out/"
      fi
    '' else ''
      if [ -z "$(ls -A "$out")" ]; then
        echo "docdir: the plugin ${name} wrote no files to DOCDIR_OUT" >&2
        exit 1
      fi
      mkdir -p "$out/nix-support"
      echo "doc ${name} $out" >> "$out/nix-support/hydra-build-products"
    ''));
}
