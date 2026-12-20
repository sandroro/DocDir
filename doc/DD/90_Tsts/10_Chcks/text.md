# Package Tests

Most packages test themselves while they are built, e.g. with `redo check` or by comparing with fixtures.
These packages are part of `checks`, so their tests run with `nix flake check`.

Additional checks:

* `lib` runs the unit tests of the DocDir Nix library in `lib/tests.nix`.
* `store-add-item` ensures that the sh and the rust implementation of `docdir--store-add-item` create the same store.
* `csf2x` and `json2ics` run the converters with their test data.

The tests of `nix-prefetch-urls` and `gather-doors` need network access or a DOORS installation and are not part of `checks`.
