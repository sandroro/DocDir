{ lib
, dockerTools
, writeShellApplication
, writeTextDir
, writeText
, linkFarm
, nix
, bashInteractive
, coreutils
, findutils
, gnugrep
, docdir
}:

# cli: the package docdir of the flake
# nixpkgs: the input nixpkgs of the flake, read when evaluating a configuration
# warmUp: root of a configuration, the tools of all stages of its documents are added to the image
{ cli, nixpkgs, warmUp, tag ? "latest" }:

let
  # all outputs of all documents, sources use the same tools
  warmUpConfig =
    let
      config = builtins.fromTOML (builtins.readFile (warmUp + "/docdir.toml"));
      # and the plugins of the configuration
      all = d: d // { outputs = lib.unique ((docdir.fromConfig { root = warmUp; inherit config; }).knownOutputs ++ (d.outputs or [ ])); };
    in
    config // { documents = lib.mapAttrs (n: all) (config.documents or { }); };

  # the inputs of each stage, without the stage itself, so a build in the container needs no download
  buildInputs =
    let
      fromConfig = docdir.fromConfig { root = warmUp; config = warmUpConfig; };
      stages = env: lib.filter lib.isDerivation
        (map (s: env.${s} or null) ([ "collectionWorkdir" "store" "mergedStore" "full" "prep1" "prep2" "prep3" "prep4" ] ++ env.configOutputs ++ env.configTransforms));
    in
    writeText "docdir-build-inputs" (lib.concatMapStrings
      (env: lib.concatMapStrings (drv: "${drv.inputDerivation}\n") (stages env))
      (lib.attrValues fromConfig.documents));

  # files written by docdir as root belong to the owner of the working directory
  entrypoint = writeShellApplication {
    name = "docdir-entrypoint";
    runtimeInputs = [ cli coreutils findutils ];
    text = ''
      start=$(mktemp)
      status=0
      docdir "$@" || status=$?
      owner=$(stat -c %u:%g .)
      if [ "$(id -u)" = 0 ] && [ "$owner" != 0:0 ]; then
        find . -user 0 -cnewer "$start" -exec chown -h "$owner" {} +
      fi
      rm -f "$start"
      exit "$status"
    '';
  };

  # registered in the Nix database of the image, nixpkgs is read when evaluating a configuration
  warmUpLinks = linkFarm "docdir-warm-up" [
    { name = "share/docdir/build-inputs"; path = buildInputs; }
    { name = "share/docdir/nixpkgs"; path = nixpkgs; }
  ];

  nixConf = writeTextDir "etc/nix/nix.conf" ''
    experimental-features = nix-command flakes
    # a container has no user namespaces, builds run as root
    sandbox = false
    build-users-group =
    # everything is in the image, nothing is downloaded
    substituters =
    max-jobs = auto
  '';
in
dockerTools.streamLayeredImage {
  name = "docdir";
  inherit tag;
  includeNixDB = true;
  # nix path-info -rSh $(nix build --print-out-paths .#docker-image.buildInputs)
  passthru = { inherit buildInputs; };
  contents = [
    entrypoint
    cli
    nix
    bashInteractive
    coreutils
    findutils
    gnugrep
    nixConf
    warmUpLinks
    dockerTools.caCertificates
    dockerTools.fakeNss
    dockerTools.usrBinEnv
    dockerTools.binSh
  ];
  maxLayers = 120;
  extraCommands = ''
    mkdir -p -m 1777 tmp
    mkdir -p root work
  '';
  config = {
    Entrypoint = [ "docdir-entrypoint" ];
    Cmd = [ "build" ];
    WorkingDir = "/work";
    Env = [
      "PATH=/bin"
      "HOME=/root"
      "USER=root"
      "NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
    ];
    Labels = {
      "org.opencontainers.image.source" = "https://github.com/sandroro/DocDir";
      "org.opencontainers.image.description" = "DocDir: build the documents of a docdir.toml";
    };
  };
}
