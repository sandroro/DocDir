# Tests

DocDir is tested with Nix.
All tests are part of the flake output `checks` and run with:

```
nix flake check
```

A single test is built with `nix build .#checks.x86_64-linux.<name>`.
