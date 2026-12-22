{
  description = "DocDir flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/278fc0985ac9e8660f513971a9192699f0b63dd1"; # nixos-26.11
  };

  outputs = { self, nixpkgs } @ args:
    let
      config = import ./config.nix args;
      overlay = import ./overlay.nix;
      nixosModule = { imports = import ./modules/list.nix; };
      systems = [ "x86_64-linux" ];
      pkgsFor = system: import nixpkgs {
        inherit system config;
        overlays = [ overlay ];
      };
      legacyPackages = nixpkgs.lib.genAttrs systems (system:
        { inherit (pkgsFor system) docdir diff-pdf; });
      tests = nixpkgs.lib.genAttrs systems (system:
        import ./tests { pkgs = pkgsFor system; docdirCli = self.packages.${system}.docdir; });
    in
    {
      inherit overlay nixosModule legacyPackages;
      lib = import ./lib nixpkgs.lib;

      checks = nixpkgs.lib.mapAttrs
        (system: t: t.checks // {
          # shellcheck while building
          cli = self.packages.${system}.docdir;
          # Saxon uses its class data sharing archive: the JVM warns if a jar differs from the archive
          saxon-cds =
            let pkgs = pkgsFor system; in
            pkgs.runCommandLocal "saxon-cds" { } ''
              echo '<a/>' > in.xml
              echo '<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"><xsl:template match="/"><b/></xsl:template></xsl:stylesheet>' > in.xslt
              ${pkgs.docdir.saxon}/bin/saxon in.xml in.xslt 2> warnings | grep -q '<b/>'
              if [ -s warnings ]; then cat warnings; exit 1; fi
              touch "$out"
            '';
          # the documentation of DocDir uses more features than the golden examples, e.g. PlantUML activity diagrams
          doc-DD = (pkgsFor system).linkFarm "doc-DD" (map
            (output: { name = output; path = (pkgsFor system).docdir.doc.DD.${output}; })
            [ "pdf" "html" ]);
          # the tools in the Docker image stay below 1.75 GiB, see doc/DD, chapter Docker Image
          image-size =
            let
              pkgs = pkgsFor system;
              closure = pkgs.closureInfo { rootPaths = [ self.packages.${system}.docker-image.buildInputs ]; };
            in
            pkgs.runCommandLocal "docdir-image-size" { } ''
              size=$(cat ${closure}/total-nar-size)
              echo "tools of the image: $((size / 1048576)) MiB"
              if [ "$size" -gt $((1792 * 1048576)) ]; then
                echo "the image grew above 1.75 GiB" >&2
                exit 1
              fi
              touch "$out"
            '';
        })
        tests;

      packages = nixpkgs.lib.genAttrs systems (system: rec {
        docdir = (pkgsFor system).callPackage ./pkgs/cli { inherit ((pkgsFor system).docdir) gather-jira nix-prefetch-urls; } { flake = self; };
        default = docdir;
        # the documents of tests/fixtures/config warm up the image
        docker-image = (pkgsFor system).callPackage ./pkgs/docker-image { } {
          cli = docdir;
          inherit nixpkgs;
          warmUp = ./tests/fixtures/config;
        };
      });

      apps = nixpkgs.lib.mapAttrs
        (system: t: {
          update-golden = {
            type = "app";
            program = "${t.update-golden}";
          };
        })
        tests;
    };
}
