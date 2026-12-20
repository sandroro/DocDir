{
  description = "DocDir flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/b134951a4c9f3c995fd7be05f3243f8ecd65d798"; # nixos-24.05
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
        import ./tests { pkgs = pkgsFor system; });
    in
    {
      inherit overlay nixosModule legacyPackages;
      lib = import ./lib nixpkgs.lib;

      checks = nixpkgs.lib.mapAttrs (system: t: t.checks) tests;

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
