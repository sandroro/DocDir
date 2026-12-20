{ writeShellApplication, coreutils }:

# flake: DocDir source, see flake.nix
{ flake }:

writeShellApplication {
  name = "docdir";
  # nix is taken from PATH, it has to match the installed daemon
  runtimeInputs = [ coreutils ];
  runtimeEnv.DOCDIR_FLAKE = "path:${flake}";
  text = builtins.readFile ./docdir.sh;
}
