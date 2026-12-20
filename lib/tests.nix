{ lib ? (builtins.getFlake (toString ../.)).inputs.nixpkgs.lib }:
let
  inherit (lib) runTests;
  docdir = import ./. lib;
in
runTests {
  testParseDdUri = {
    expr = docdir.parseDdUri "dd:urn:123?a=1&b=2";
    expected = {
      path = "urn:123";
      query.a = "1";
      query.b = "2";
    };
  };
  testInsertBefore = {
    expr = docdir.insertBefore "d" "c" [ "a" "b" "d" ];
    expected = [ "a" "b" "c" "d" ];
  };
  testInsertAfter = {
    expr = docdir.insertAfter "b" "c" [ "a" "b" "d" ];
    expected = [ "a" "b" "c" "d" ];
  };
  testMinSchedulingPriority = {
    expr = docdir.minSchedulingPriority [ 55 22 77 ];
    expected = 22;
  };
  testMinSchedulingPriorityDefault = {
    expr = docdir.minSchedulingPriority [ ];
    expected = 100;
  };
  testRelativePathFilter = {
    expr = docdir.relativePathFilter ./. (p: t: p == "/tests.nix") (toString ./tests.nix) "file";
    expected = true;
  };
}
