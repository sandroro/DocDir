# GitHub Workflows

Development happens on `develop`, `main` contains the releases.
Pull requests target `develop`, larger features collect their pull requests on a branch `feature/*` first.
A release merges `develop` into `main`.

The workflow `ci` runs `nix flake check` for each pull request and each push to `main` and `develop`.
Afterwards `tests/cli-test.sh` runs `docdir build` and `docdir gather` with `tests/fixtures/config/docdir.toml`, a local Jira and a local server for the external objects as in a document repository.
The PDFs of the examples are uploaded as artifact `example-pdfs` for visual review.
The job `image` builds the Docker image and runs `tests/image-test.sh`:
it builds `tests/fixtures/config` with changed text in the container without network, the outputs have to belong to the owner of the working directory.
Afterwards `tests/image-push-test.sh` publishes the image with `pkgs/docker-image/push.sh` to a local registry, which already holds the uncompressed image of the same content as `ghcr.io` holds the first published image:
all tags have to exist with compressed layers only, no layer of the uncompressed image is reused, and the image pulled from the registry runs.
Then the job runs the action of `action.yml` with the same image on `tests/fixtures/config`, as a document repository uses it.

The workflow `image` publishes the Docker image to `ghcr.io` for each push to `main` and each tag `vX.Y.Z`, after the same test.
It pushes with `pkgs/docker-image/push.sh` and `skopeo`, which compresses the layers, `docker push` would upload the uncompressed layers of `docker load`.
The layers are compressed into an OCI directory before the upload, otherwise `skopeo` reuses uncompressed layers of the same content in the registry.
Afterwards the job `attest` signs an attestation for the digest of the image, see chapter Docker Image.

The workflow `update-golden` runs `nix run .#update-golden` and commits the changed golden files to the branch.
It is started manually for a branch or by adding the label `update-golden` to a pull request.
It refuses to run on `main` and `develop`.
Afterwards it starts `ci` for the new commit.

The workflow `security` is described in the next chapter.
