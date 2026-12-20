# Importer Fixtures

The importer tests use synthetic raw data in `tests/fixtures`.
It contains no data of real projects.

* `tests/fixtures/jira` contains issues as written by `gather-jira`: one JSON file per issue, named by the issue id.
* `tests/fixtures/doors` contains a DOORS module as written by `gather-doors`: one directory per module with a JSON file for the module (`M-…`) and one per object (`O-…`).

The golden test of an importer contains the created working directory (`workdir`) and the compiled store (`store`).

`tests/fixtures/config` contains a document repository with a `docdir.toml`.
Its cache `docdir-cache/jira/Issues` contains the issues of `tests/fixtures/jira`, the DOORS source refers to `tests/fixtures/doors` with `dir`.
