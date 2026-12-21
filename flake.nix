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
