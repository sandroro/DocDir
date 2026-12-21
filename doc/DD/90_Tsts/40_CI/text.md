# GitHub Workflows

Development happens on `develop`, `main` contains the releases.
Pull requests target `develop`, larger features collect their pull requests on a branch `feature/*` first.
A release merges `develop` into `main`.

The workflow `ci` runs `nix flake check` for each pull request and each push to `main` and `develop`.
Afterwards `tests/cli-test.sh` runs `docdir build` and `docdir gather` with `tests/fixtures/config/docdir.toml`, a local Jira and a local server for the external objects as in a document repository.
The PDFs of the examples are uploaded as artifact `example-pdfs` for visual review.

The workflow `update-golden` runs `nix run .#update-golden` and commits the changed golden files to the branch.
It is started manually for a branch or by adding the label `update-golden` to a pull request.
It refuses to run on `main` and `develop`.
Afterwards it starts `ci` for the new commit.

The workflow `security` is described in the next chapter.
