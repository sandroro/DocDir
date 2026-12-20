{ stdenvNoCC
, font-awesome_5
, artwork
, redo-apenwarr
, zip
, makeWrapper
, lib
, libxslt
, getopt
, libxml2
, gnused
, saxonb
, html-tidy
, pipeline
, typescript
}:
let
  libs = [
    getopt
    libxslt
    saxonb
    html-tidy
  ];

  self = stdenvNoCC.mkDerivation {
    name = "docdir-export-html";

    src = ./.;

    DOCDIR_LOGO = "${artwork}/docdir.svg";
    FONTAWESOME = "${font-awesome_5}/share/fonts/opentype/Font Awesome 5 Free-Solid-900.otf";

    nativeBuildInputs = [
      typescript # only needed for NVim LSP tsserver
    ];

    buildInputs = [
      redo-apenwarr
      makeWrapper
    ] ++ libs;

    postInstall = ''
      wrapProgram $out/bin/docdir-export-html \
        --prefix PATH ":" ${lib.makeBinPath libs} \
        --set DOCDIR_EXPORT_HTML "$out"
    '';

    passthru.mkDerivation =
      lib.makeOverridable ({ src
                           , version ? ""
                           , buildId ? ""
                           , deploy ? false
                           , htmlOutputs ? "multi"
                           , dname ? src.dname
                           , schemas ? src.schemas
                           , buildInputs ? [ ]
                           , xsltInputs ? [ ]
                           , meta ? { }
                           , jobsets ? null # jobsets = {latest, configured} 
                           , ...
                           } @args:
        stdenvNoCC.mkDerivation ({
          inherit dname schemas;
          name = "dd-html-${dname}";
          meta = lib.recursiveUpdate
            {
              schedulingPriority = src.meta.schedulingPriority - 1;
            }
            meta;
          buildInputs = [
            gnused
            libxml2
            zip
          ] ++ buildInputs;
          buildPhase = ''
            runHook preBuild
            mkdir www

            cp ${pipeline.includeXslt xsltInputs} project.xslt
            ${self}/bin/docdir-export-html . "${toString version}" "${buildId}" "${toString deploy}" "${htmlOutputs}" www

            runHook postBuild
          '';
          outputs = [ "out" "archive" ];
          installPhase =
            let
              subtype = lib.optionalString (htmlOutputs == "single") "-one";
              jobsetsJson = "jobsets = ${builtins.toJSON(jobsets)}";
            in
            ''
              runHook preInstall

              mkdir -p $out/nix-support
              cp -r -t $out www/.
              echo "doc html${subtype} $out" > $out/nix-support/hydra-build-products

              # disable online features if no jobsets defined 
              ${
              if jobsets == null then 
                ''sed -i '/:root {/a \  --internal-display: none;'  $out/style.css''
              else 
                ''sed -i 1i\\'${jobsetsJson}\' $out/script.js''
              } 

              mkdir -p $archive/nix-support
              cd www
              # disable online features for archive
              sed -i '/:root {/a \  --internal-display: none;'  style.css
              # fixup (since this is done after installPhase)
              touch -a -m -t 197001010000 *.xml *.html
              zip -9 $archive/archive.zip *
              ! xmllint --xpath '//*[contains("img object", local-name())]/@*[contains("src data",name()) and starts-with(., "objects/")]' index.xml \
              | sed -E 's/.*="(.*)"/\1/' \
              | xargs -r zip -9 $archive/archive.zip
              echo "file source-dist $archive/archive.zip" > $archive/nix-support/hydra-build-products

              runHook postInstall
            '';
        } // removeAttrs args [ "buildInputs" "meta" "jobsets" ]));
  };
in
self
