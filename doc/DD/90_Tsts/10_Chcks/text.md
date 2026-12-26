# Package Tests

Most packages test themselves while they are built, e.g. with `redo check` or by comparing with fixtures.
These packages are part of `checks`, so their tests run with `nix flake check`.

Additional checks:

* `lib` runs the unit tests of the DocDir Nix library in `lib/tests.nix`.
* `store-add-item` ensures that the sh and the rust implementation of `docdir--store-add-item` create the same store.
* `csf2x` and `json2ics` run the converters with their test data.
* `config` builds the documents of `tests/fixtures/config/docdir.toml` and checks the template, the collection with a Jira and a DOORS source, the external object from the cache and the outputs.
  It also checks that invalid configurations are refused.
  The plugins of `tests/fixtures/config/plugins` write an output (`site`) and change the document (`notice`).
* `plugin-interface` validates the output of the stages `full` to `prep4` of several documents against the interface of plugins
  and checks that an invalid result of a plugin stops the build.
* `plugin-guard` changes documents like a plugin in `transforms` (`tests/plugin-guard.py`):
  a loss of content of the source is refused, changed and added items are annotated.
* `auto-link-glo` checks which abbreviations and terms are linked in the texts of `tests/fixtures/auto-link-glo`:
  case, plural, the longest match, punctuation, Unicode and a text with thousands of matches.
* `cli` builds the command line `docdir`, which runs `shellcheck`.
* `action` runs the scripts of `action.yml` with a `docker` which records its arguments, see `tests/action-test.sh`:
  the image of each kind of ref, the arguments of each input and that the netrc file is removed.
* `image-size` fails if the tools of the Docker image exceed 2.5 GiB.
* `doc-DD` builds PDF and HTML of this documentation, which uses more than the golden examples, e.g. activity diagrams of PlantUML.
* `saxon-cds` fails if the JVM of Saxon warns, e.g. because its class data sharing archive does not match the jars.
* `gather-jira` downloads the issues of `tests/fixtures/jira` from a local Jira (`tests/jira-mock.py`) into a cache entry.
  It checks paging, the manifest, that the credentials are neither in the cache nor in the log and that a failed download keeps the entry.

The tests of `nix-prefetch-urls` and `gather-doors` need network access or a DOORS installation and are not part of `checks`.

`tests/bench.sh [DOC...]` measures the stages of documents, e.g. `tests/bench.sh examples.WorkingDir DD`.
It builds each stage again and prints its time, the stages record their run times in `nix-support` as well.
