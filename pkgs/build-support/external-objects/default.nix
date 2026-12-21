{ lib
, fetchurl
, gather-object-meta
, jq
, jqWrapper
, jqPkgs
, runCommandLocal
, tree2dir
, requireFile
}:
{
  # entries: replace the entries of src/<filterDname>.json
  # objects: files by sha256, e.g. from a cache, otherwise they must be in the store already
  import-external-objects = { src, filterDname, urn, entries ? null, objects ? { } }:
    let
      dump = n: o: builtins.toFile n (builtins.toJSON o);

      importInput =
        let
          jsonFile = src + "/${filterDname}.json";
        in
        if entries != null then entries
        else lib.optionals (builtins.pathExists jsonFile) (lib.importJSON jsonFile);

      gather = n: o: runCommandLocal n
        rec {
          name = "noname";
          src = objects.${o.sha256} or (requireFile {
            name = "noname";
            # the license of an external object is not known, requireFile marks it as unfree
            meta.license = lib.licenses.unknown;
            inherit (o) url sha256;
            message = ''
              It is unlikly that your nix daemon can download a prefechted
              external object. Activate project Hydra as substituter or
              download manually:
              $ nix-prefetch-url --type sha256 --name ${name} "${o.url}"
            '';
          });
          nativeBuildInputs = [ jq gather-object-meta ];
        }
        ''
            gather-object-meta "$src" \
          | jq -c --argjson o '${builtins.toJSON o}' '$o + .' > $out
        '';

      ext = map
        (o:
          (if o ? sha256 then gather else dump)
            "out.json"
            (o // { alias = builtins.hashString "sha256" o.name; })
        )
        (builtins.filter
          (i: if i ? dname then i.dname == filterDname else true)
          importInput);
    in
    # To avoid project cross dependencies, this derivation should not depend on not used external objects.
    runCommandLocal "docdir-import-external-objects-${filterDname}"
      { nativeBuildInputs = [ (jqWrapper.override { plugins = [ jqPkgs.url ]; }) tree2dir ]; }
      (''
        mkdir -p "$out"
        cd "$out"
        hash=$(echo -n '${urn}${filterDname}' | sha256sum)
        name="urn:hash:sha256:''${hash:0:64}"
        echo -n "$name" > name.txt
        echo -n article > type.txt
        echo -n '# External Objects for ${filterDname}' > text.md
      '' + lib.optionalString (builtins.length ext > 0) ''
        jq -s --arg name "$name" -f ${./gen-catalog.jq} ${builtins.concatStringsSep " " ext} \
        | tree2dir
      '');

}
