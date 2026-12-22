# Plan: DocDir as CI build action

Goal: build DocDir documents from GitHub Actions or Bamboo with a Docker image.
Templates, schemas, the document structure and downloaded Jira/DOORS data are passed in from outside.

The work is split into pull requests that build on each other.
Each one is covered by tests that run in CI.

## Current state

- All interfaces are described with Nix, pinned to nixpkgs 22.11.
- A document is a Nix expression (`pipeline.env`).
  Templates are Nix arguments: `texInputs` and `xsltInputs` of the PDF export, `xsltInputs` of prep2 to prep4 and HTML, `schemas`, `withIdentifierRegister`.
  Configuring a document requires writing Nix.
- Tests exist per package (`redo check`, fixtures in `core` and `compile-workdir`, `xslt-url-parser`, `import-files`), but there is no `checks` output and no CI.
  `lib/tests.nix` fails (`runTests` is missing in the flake's `lib`).
- Jira, DOORS and external objects are already split into two steps:
  the gather services download raw data into a data repository (`runAndPush`),
  the import derivations turn the raw data into a WorkingDir without network access.

## A - Tests and CI (nixpkgs 22.11)

- Flake output `checks.x86_64-linux`, collecting the existing package tests and the fixed `lib/tests.nix`.
- Golden tests: the output of the example documents is compared to files checked into `tests/golden`.
  - `fragment.full.xml` of the stages `full` and `prep4`
  - HTML
  - PDF as page count and text (`pdftotext`)
- Golden tests for `import-jira` and `import-doors` with synthetic raw data.
- `nix run .#update-golden` writes the current output to `tests/golden`.
- GitHub workflows:
  - `ci`: runs `nix flake check`
  - `update-golden`: regenerates the golden files on a runner and commits them to the branch

## B - Update nixpkgs

Step by step, one commit per NixOS release, up to the current stable release.
Changes of golden files are reviewed and explained per step.

Known topics:

- ConTeXt: newer TeX Live releases default to LMTX, the patches of `texlive-context` target MkIV.
  MkIV is kept first (`context --luatex`), LMTX is a separate change.
- `texlive.combine` → `texlive.withPackages`
- `runCommandNoCC` → `runCommand`
- `cargoSha256` → `cargoHash`
- `mkYarnPackage` (csf2x, json2ics)
- Pandoc 2.19 → 3.x: `--self-contained` → `--embed-resources`, custom writer
- jq: `--argfile` was removed in jq 1.7 (`import-jira`), the jq 1.6 patches
- GCC 14 and old C sources (jq 1.6, unrtf)
- Flake outputs `overlay`, `nixosModule` → `overlays.default`, `nixosModules.default` (old names kept)

Saxon-B 8.8 and PlantUML stay pinned to keep the output stable.

## C - Configuration from outside

A `docdir.toml` in the document repository (read with `builtins.fromTOML`, no IFD):

```toml
[document]
name = "MyReqSpec"
src = "doc/MyReqSpec"
outputs = ["pdf", "html"]
schemas = ["schemas/my.meta.item.rnc"]

[pdf]
tex = ["templates/corporate.tex"]
xslt = ["templates/pdf-extra.xslt"]
identifierRegister = true

[html]
xslt = []
```

- `docdir.fromConfig` creates the `pipeline.env` from it, collections included (in the overlay, not in `lib`, because it needs the pipeline).
  Several documents are described with `[documents.<name>]`, the top level holds defaults for all documents.
- `docdir build --config docdir.toml --out dist/` runs the build and copies the results to `dist/<document>/<output>/`.
- Tests: parsing of the configuration and an end-to-end build of an example with a custom template.

## C2 - Cache for downloaded data

The downloaded Jira, DOORS and external object data is a directory with a fixed layout.
Each source has a subdirectory in the format the gather scripts already write, so existing data repositories can be used as they are.
A `manifest.json` per source records source, JQL or module list, time of download, DocDir version and content hash.

```toml
[cache]
dir = "docdir-cache"
mode = "offline"     # offline | refresh-missing | refresh

[[jira]]
name = "MYPROJ"
url = "https://jira.example/jira"
jql = "project = MYPROJ"

[[doors]]
name = "SRS"

[documents.MyReqSpec]
src = "doc/MyReqSpec"
deps = ["MYPROJ", "SRS"]
```

- Each source is a document of the configuration, other documents contain it with `deps` (collection) and reference its items.
  The imported working directories are documents on their own (name, type, build rules), mounting them as a chapter of another document does not fit.

- `offline` (default) only reads the cache.
  The build is reproducible and works without network access.
  A missing entry fails with a clear message.
- `docdir gather jira` fills the cache.
  Credentials are passed by environment or secret file (`NETRC`) and never end up in the cache or the log.
- DOORS is only imported, not gathered:
  gathering requires wine, the DOORS client, a license and an X server.
  The data is provided by the existing NixOS service or a DOORS export.

All ways to provide the cache are supported and documented:

- data repository as today (`runAndPush`), checked out as second repository or submodule
- CI cache (`actions/cache`, Bamboo artifacts) filled by a scheduled `docdir gather` job
- `docdir gather` in the build job (`refresh-missing`, `refresh`)
- any mounted directory

Tests: `gather-jira` against a local mock server, parsing of the cache configuration, missing cache, document with Jira and DOORS content built from the cache.

## C2b - External objects

External objects need two steps: the export `ext-links` of a document lists the referenced URLs, `docdir gather external-objects` downloads them into the cache.

```toml
[external-objects]
enabled = true
```

- The catalog of each document (`import-external-objects`) is contained like a document of `deps`, the references need their destination in the document.
  Objects of the catalog of a dependency are not added again.
- The downloaded files are added to the Nix store from the cache with `builtins.path` and their `sha256`.
  This is the same store path as `requireFile`, so the build works without a substituter and without `nix-store --add-fixed`.
- Tests: a document referencing an external object, built from the cache.

## D - Docker image, GitHub Action, Bamboo

Split into D1 (image, test, publishing) and D2 (composite action `uses: sandroro/DocDir@v1` running the image, selected by `github.action_ref`, a reusable workflow on top, both used by the own CI, documentation for GitHub Actions and Bamboo).
D2 provides no reusable workflow, it cannot determine its own ref and therefore not the matching image.
The action derives the ref from `github.action_path`, `github.action_ref` is not reliable in composite actions.
D1 builds the image with `dockerTools.streamLayeredImage` instead of a `Dockerfile`, the warm-up build is the inputs of all stages of `tests/fixtures/config`.

- `Dockerfile` based on `nixos/nix`:
  DocDir in `/opt/docdir`, an example document is built while creating the image, so stdenv and all tools are in the store.
  `nix.conf` with `sandbox = false` and no substituters for offline builds.
  Entry point `docdir`.
- Workflow building the image and pushing it to `ghcr.io`, tags `main`, `vX.Y.Z`, `sha-…`.
- `action.yml`, usage: `uses: sandroro/DocDir@v1` with `config: docdir.toml`.
- Documentation for Bamboo (Docker task, artifact definition) and for file permissions of `/work`.
- Test: `docker run --network none` with mounted document and cache, output compared to golden files.
- The image contains the gather tools except the DOORS gatherer.

Alternative considered: an image without Nix, running the stage scripts directly.
Smaller, but duplicates the build logic of all stages.
It can replace the image later without changing the interface.

## E - Framework updates

On a branch `feature/framework-updates`, one pull request each, smallest first:

1. Remaining API changes: `texlive.withPackages`, `runCommand`, unrtf from nixpkgs with the DocDir patches.
2. jq 1.6 → 1.8, the patches `sha256` and `pretty` ported.
3. PlantUML 1.2022 → 1.2026, the release jar with `docdir.jre`.
4. Saxon-B 8.8 → Saxon-HE 12: `saxon:next-in-chain` replaced, Java 21, no Java 8 runtime in the image.
5. ConTeXt MkIV → LMTX: deferred, see Later.
   The templates avoid what LMTX dropped (memory streams, defaults of `\MPvar`), MkIV stays.
6. Performance: Saxon-HE starts slower than Saxon-B.
   A chain of stylesheets runs in one Java process (`saxon-chain`), the classes come from a class data sharing archive.
   `tests/bench.sh` measures the stages, `doc-DD` checks the documentation of DocDir.

Changes of golden files are reviewed and explained per pull request.

## Later

- ConTeXt LMTX: the version of TeX Live 2025 (2026.02.19) counts one page too many in `\totalnumberofpages`, even in a minimal document.
  Templates of projects are MkIV code and may break.
- image without Nix
- GitHub Marketplace: a repository `docdir-action` with `action.yml` only, which calls `sandroro/DocDir@vX`.
  The Marketplace refuses repositories with workflows, the logic, tests and the coupling to the image stay in DocDir.
