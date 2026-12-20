# GitHub Workflows

The workflow `ci` runs `nix flake check` for each pull request and each push to `main`.
Afterwards it runs `docdir build` with `tests/fixtures/config/docdir.toml` as in a document repository.
The PDFs of the examples are uploaded as artifact `example-pdfs` for visual review.

The workflow `update-golden` runs `nix run .#update-golden` and commits the changed golden files to the branch.
It is started manually for a branch or by adding the label `update-golden` to a pull request.
It refuses to run on the default branch.
Afterwards it starts `ci` for the new commit.

The workflow `security` is described in the next chapter.
