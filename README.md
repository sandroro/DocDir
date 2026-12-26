![DocDir logo](./pkgs/artwork/docdir.svg)

Documentation as code, built-in traceability, collaborative workflows - this is DocDir!

DocDir is a predefined XML schema supported by **extensive tooling**.
It serves as a collection of sensible defaults and can be **augmented** in every way.
The [tooling](#tooling) includes **input interfaces** for transforming data into the XML schema
as well as output interfaces for **generating styled documents**.

All interfaces and corresponding transformations are described using the [Nix package manager][NixPkgManager].
Documents are setup as [Nix Flakes][NixFlakes] using the DocDir library.

## Features 

DocDir is built to suit professional needs and is developed with expandability in mind.

Its built-in **traceability** allows to backtrack a code change to the corresponding requirement.
The full path of links can be defined:
From conversation notes to the requirement to the code change to the automated test and so on.

Having connected everything, that belongs together, allows you to **review it all in one pull request**:
requirement change, ICD change, code change, test change.

Instead of just reviewing the [DocDir WorkingDir](#workingdir-interface) plain text files
you could automatically build the documents with a Nix CI like [Hydra][Hydra] and have a look at the output.

DocDir's **collaborative workflows** are git-based and thus
easily integrated with existing software projects.
If the documentation is maintained, it will always match the software state - finding
documentation for old software versions made easy!

DocDir natively supports **cross-document references**, documents which belong together are
defined as collection and deployed together resolving all references. The deployment feature
also provides mechanisms to ensure **full reproducibility**. 

## Tooling

### Provided input interfaces

- **WorkingDir** - DocDir file structure, Markdown-based
- Atlassian **Jira** - pulling tasks into the document
- IBM **DOORS** - pulling requirements into the document

### Provided output interfaces

- **PDF** - custom ConTeXt themes supported
- **HTML** - your document in the browser
- **CSV** - structured documents can be tables
- **Plugins** - your own output or pipeline step, e.g. a [Vue website](./examples/vue-site)

### WorkingDir interface

WorkingDir is the most used input interface.
It maps the DocDir XML schema to a file structure, which can be **versioned easily** avoiding merge conflicts.

Each part of the document, which needs its own UUID, is put into a separate directory.
These directories are nested to describe the document's hierarchy (chapters, subchapters etc.).

WorkingDir can natively be filled with a **wide range of content types**:
- Markdown - the powerful Pandoc flavor
- CSV - native table support
- HTML
- PDF
- files which are converted to images
    - PlantUML
    - Mermaid
    - ditaa
    - DOT
    - Pikchr
- standard image formats
    - SVG
    - PNG
    - JPEG

## Build from a configuration

Documents, templates and schemas of a document repository are described in a `docdir.toml`:

```
nix run github:sandroro/DocDir -- build --config docdir.toml --out dist
```

Data of Jira and DOORS and external objects are read from a cache directory, filled with `docdir gather` or provided otherwise.
Details are described in `doc/DD`, chapter Configuration.

The Docker image contains all tools, a build needs no network access:

```
docker run --rm --network none -v "$PWD:/work" ghcr.io/sandroro/docdir:main build --out dist
```

In GitHub Actions the action runs the image:

```yaml
- uses: sandroro/DocDir@v1
  with:
    config: docdir.toml
```

## Plugins

A plugin is a program of your own, which writes an additional output or changes the document as step of the pipeline.
It is registered in the `docdir.toml` and reads XML described by a schema:

```toml
[[plugins]]
name = "site"
path = "plugins/vue-site"
command = ["node", "build.mjs"]

[documents.Spec]
src = "docs/Spec"
outputs = ["pdf", "site"]
```

`examples/vue-site` is a template for a website with Vue.
Details are described in `doc/DD`, chapter Plugins.

## Documentation

DocDir's documentation is self-contained.
The technical details are described in `doc/DD`, the user manual can be found in `doc/DDMan`.

To build the full documentation use: `nix build .#docdir.doc.DDColl.pdf`.

## Tests

All tests run with `nix flake check`.
Golden tests compare the output of the examples and importers with the files in `tests/golden`,
intended changes are recorded with `nix run .#update-golden`.
Security checks cover the GitHub workflows, credentials in the sources and known vulnerabilities of dependencies.
Published Docker images have a signed attestation of their origin.
Details are described in `doc/DD`, chapter Tests.

## License

DocDir is licensed under the [GNU GPLv3][GPLv3] license. 

[NixPkgManager]: https://nixos.org
[NixFlakes]: https://nix.dev/manual/nix/latest/command-ref/new-cli/nix3-flake
[Hydra]: https://github.com/NixOS/hydra
[GPLv3]: ./LICENSE
