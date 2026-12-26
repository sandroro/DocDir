# Configuration

A document repository describes its documents in a `docdir.toml`, writing Nix is not required.
The paths of the configuration are relative to the directory of the `docdir.toml`.

```toml
# defaults for all documents
schemas = ["schemas/review.meta.item.rnc"]

[pdf]
tex = ["templates/corporate.tex"]

[documents.Spec]
src = "docs/Spec"
outputs = ["pdf", "html"]

[documents.Spec.pdf]
identifierRegister = true

[documents.Index]
src = "docs/Index"
outputs = ["html"]
deps = ["Spec"]
```

A single document can be described with `[document]` instead of `[documents.<name>]`, its name defaults to the last part of `src`.

Keys of a document:

* `src`: WorkingDir of the document.
* `name`: name of the document, only for `[document]`.
* `outputs`: stages to build, default `["pdf", "html"]`.
  Possible are `pdf`, `html`, `html-one`, `metric`, `ext-links`, `summary`, `code-insights`, `DDLinks`, `list`, `log-annotations`, `todos`, `gexf`, `glossary` and the names of plugins, see the next chapter.
* `schemas`: RELAX NG schemas in addition to the schemas of the top level.
* `deps`: documents and sources of the same configuration contained in this document, which makes it a collection.
* `transforms`: plugins which change the document, see the next chapter.

Templates per stage, in the top level for all documents or per document, e.g. `[documents.Spec.pdf]`.
The settings of a document replace the settings of the top level.

* `[pdf]`: `tex` (ConTeXt files read after the layout setup), `xslt` and `identifierRegister` (`true` or `false`).
* `[html]`, `[html-one]`: `xslt`.
* `[prep2]`, `[prep3]`, `[prep4]`: `xslt`.

Data of Jira and DOORS and external objects are configured with `[cache]`, `[[jira]]`, `[[doors]]` and `[external-objects]`, see chapter Downloaded Data.

Unknown keys, missing files and unknown outputs stop the build with a message naming the key.

Each referenced file and directory is added to the Nix store on its own.
Changes of other files of the repository, e.g. of the output directory, do not cause a rebuild.

## docdir build

The package `docdir` provides the command line:

```
nix run github:sandroro/DocDir -- build --config docdir.toml --out dist
```

Before, it downloads the cache according to `cache.mode`, see chapter Downloaded Data.
It builds all documents and copies the outputs to `<out>/<document>/<output>/`, e.g. `dist/Spec/pdf/Spec.pdf`.
Outputs of earlier builds of the same documents are replaced.
Arguments after `--` are passed to `nix build`, e.g. `--print-build-logs`.
The installed `nix` is used, `docdir build` enables flakes for its own call of `nix build`.

## From Nix

`docdir.fromConfig { root = ./.; }` returns the documents as `documents.<name>`, built like the documents of `doc`, and all outputs as `dist`.
The parsed configuration can be passed as `config`, otherwise `<root>/docdir.toml` is read.

The configuration is tested with `tests/fixtures/config`, see chapter Tests.
