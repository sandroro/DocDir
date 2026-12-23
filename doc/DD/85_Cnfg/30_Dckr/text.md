# Docker Image

The image `ghcr.io/sandroro/docdir` contains Nix, DocDir and all tools of the build, a build needs no network access:

```
docker run --rm --network none -v "$PWD:/work" ghcr.io/sandroro/docdir:main build --out dist
```

The entry point is `docdir`, the default command `build`, the working directory `/work`.
The configuration `docdir.toml` and the cache are read from the mounted directory, see the previous chapters.
`docdir gather` needs network access and the netrc file, e.g. `-v "$NETRC:/root/.netrc:ro"`.

The container runs as root, Nix needs the store.
Files written in the working directory are given to the owner of the working directory afterwards, the outputs belong to the user of the CI job.

Tags:

* `main`: the latest commit of `main`.
* `vX.Y.Z`, `vX`: releases.
* `sha-<commit>`: each published commit.

A release pushes the tag `vX.Y.Z` and moves the tag `vX`, the action `@vX` uses the image `vX`, see the next chapter.

Tags can be moved, a digest can not.
The workflow which publishes an image signs an attestation for its digest, which names the repository, the commit and the workflow.
It is checked with the GitHub CLI before a digest is used, e.g. for release `v1.2.3`:

```
gh attestation verify oci://ghcr.io/sandroro/docdir@sha256:<digest> --repo sandroro/DocDir \
  --signer-workflow sandroro/DocDir/.github/workflows/image.yml \
  --source-ref refs/tags/v1.2.3 --source-digest <commit> --deny-self-hosted-runners
```

Release `v1.0.0` has no attestation.

The image is the package `docker-image` of the flake, built with `dockerTools.streamLayeredImage`:

```
$(nix build --print-out-paths .#docker-image) | docker load
```

All documents of `tests/fixtures/config` are built with all outputs while building the image.
The inputs of their stages are part of the image and registered in its Nix database, other documents are built with the same tools.
The image uses its own `nix.conf`: no sandbox, no build users and no substituters.

The image is about 1 GB compressed, the tools of the build about 2 GiB.
The check `image-size` keeps the tools below 2.5 GiB, `nix path-info -rSh $(nix build --print-out-paths .#docker-image.buildInputs)` shows their size.
To keep the image small:

* Saxon-HE, plantuml, ditaa and jing-trang share one Java runtime (`docdir.jre`), made with `jlink` from the needed modules only.
* Mermaid needs a browser, the headless shell of Chromium is used instead of the complete Chromium.
  Unused modules of `mermaid-cli` are removed.
* ConTeXt is installed without documentation.
* SVG figures are converted with `rsvg-convert` instead of Inkscape, see chapter PDF Export.

The largest remaining parts are Mermaid with its browser (about 0.7 GiB), pandoc, ConTeXt, Python and the Java runtime.
