{
  description = "DocDir flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/50ab793786d9de88ee30ec4e4c24fb4236fc2674"; # nixos-24.11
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
