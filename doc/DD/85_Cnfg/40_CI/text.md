# CI Systems

## GitHub Actions

The action of `action.yml` runs `docdir` in the Docker image, the runner needs Docker only:

```yaml
jobs:
  documents:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - id: docdir
        uses: sandroro/DocDir@v1
      - uses: actions/upload-artifact@v7
        with:
          name: documents
          path: ${{ steps.docdir.outputs.out }}
```

The action uses the image published for its ref: `@v1` the image `v1`, `@v1.2.3` the image `v1.2.3`, `@main` the image `main` and a commit the image `sha-<commit>`.
Only these refs have an image, see the previous chapter.
The input `image` selects another image, e.g. one built in the same job.

Inputs:

* `command`: `build` (default) or `gather`.
* `config`: configuration, default `docdir.toml`.
* `out`: output directory of `build`, default `dist`.
* `cache-mode`: `offline`, `refresh-missing` or `refresh`, default `cache.mode` of the configuration.
* `args`: further arguments of the command, separated by whitespace, e.g. `jira Issues` for `gather` or `-- --print-build-logs` for `build`.
* `working-directory`: directory of the workspace in which `docdir` runs, default the workspace.
  The paths of the inputs are relative to it.
* `netrc`: netrc file with the credentials, e.g. `${{ secrets.DOCDIR_NETRC }}`.
* `image`: Docker image, default the image of the ref of the action.

The output `out` is the output directory relative to the workspace.

The workspace is mounted as `/work`, paths of the configuration have to stay in the workspace, e.g. a data repository checked out with `actions/checkout` and `path`.
The netrc file is written to `RUNNER_TEMP`, mounted read-only as `/root/.netrc` and removed afterwards.
Jobs in a container (`container:`) are not supported, the workspace path of the runner is mounted.

The cache is provided as described in chapter Downloaded Data, e.g. with `actions/cache`:

```yaml
on:
  schedule:
    - cron: "0 4 * * *"
jobs:
  gather:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: sandroro/DocDir@v1
        with:
          command: gather
          netrc: ${{ secrets.DOCDIR_NETRC }}
      - uses: actions/cache/save@v6
        with:
          path: docdir-cache
          key: docdir-cache-${{ github.run_id }}
```

The build jobs restore the latest entry with `actions/cache/restore` and `restore-keys: docdir-cache-` and build `offline`.

A reusable workflow is not provided:
it cannot determine its own ref and therefore not the matching action and image.

## Bamboo

A script task runs the image on an agent with Docker:

```yaml
---
version: 2
plan:
  project-key: DOC
  key: SPEC
  name: Documents
stages:
  - Build:
      jobs:
        - Build
Build:
  tasks:
    - checkout
    - script:
        - docker run --rm -v "$PWD:/work" ghcr.io/sandroro/docdir:v1 build --out dist
  artifacts:
    - name: documents
      location: dist
      pattern: "**/*"
```

The outputs belong to the user of the agent, see the previous chapter.
For downloads, the netrc file is created from plan variables, Bamboo masks variables whose name contains `password`:

```
printf 'machine jira.example.com login %s password %s\n' "$bamboo_jira_user" "$bamboo_jira_password" > "$PWD/../netrc"
docker run --rm -v "$PWD:/work" -v "$PWD/../netrc:/root/.netrc:ro" ghcr.io/sandroro/docdir:v1 build --cache-mode refresh
rm "$PWD/../netrc"
```

The cache can be shared as artifact of a plan which runs `docdir gather` and downloaded by the build plans.
