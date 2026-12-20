{ writeShellApplication, coreutils, findutils, jq, gather-jira }:

# flake: DocDir source, see flake.nix
{ flake }:

writeShellApplication {
  name = "docdir";
  # nix is taken from PATH, it has to match the installed daemon
  runtimeInputs = [ coreutils findutils jq gather-jira ];
  runtimeEnv = {
    DOCDIR_FLAKE = "path:${flake}";
    DOCDIR_VERSION = flake.shortRev or flake.dirtyShortRev or "unknown";
  };
  text = builtins.readFile ./docdir.sh;
}
