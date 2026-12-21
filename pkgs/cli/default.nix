{ writeShellApplication, coreutils, findutils, jq, gather-jira, nix-prefetch-urls }:

# flake: DocDir source, see flake.nix
{ flake }:

writeShellApplication {
  name = "docdir";
  # nix is taken from PATH, it has to match the installed daemon
  runtimeInputs = [ coreutils findutils jq gather-jira nix-prefetch-urls ];
  runtimeEnv = {
    DOCDIR_FLAKE = "path:${flake}";
    DOCDIR_VERSION = flake.shortRev or flake.dirtyShortRev or "unknown";
  };
  text = builtins.readFile ./docdir.sh;
}
