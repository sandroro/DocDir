# Downloaded Data

Data of Jira and DOORS is downloaded before the build into a cache directory.
The build reads the cache only and works without network access.

```toml
[cache]
dir = "docdir-cache"   # default
mode = "offline"       # default, or refresh-missing, refresh

[[jira]]
name = "Issues"
url = "https://jira.example.com/jira"
jql = "project = DEMO"

[[doors]]
name = "Reqs"
dir = "data/doors/00013b04"

[documents.Spec]
src = "docs/Spec"
deps = ["Issues", "Reqs"]
```

Each source is a document of the configuration with the given name.
By default only its store is built, other documents contain it with `deps` and reference its items.
`outputs` builds outputs of a source like of a document.

Keys of a source:

* `name`: name of the document.
* `url`, `jql`: Jira server and filter, only for `[[jira]]`.
* `dir`: cache entry, relative to the configuration, default `<cache.dir>/<jira|doors>/<name>`.
* `outputs`: stages to build, default none.

## Cache Entries

A cache entry contains the files as the gather scripts write them, so existing data repositories can be used as they are:

* Jira: one JSON file per issue, as written by `gather-jira`.
* DOORS: the directory of one module with a JSON file for the module (`M-…`) and one per object (`O-…`), as written by `gather-doors`.

`docdir gather` adds `inputs.json` with URL and JQL, as the NixOS service does, and `manifest.json`:

```json
{
  "source": "jira",
  "name": "Issues",
  "url": "https://jira.example.com/jira",
  "jql": "project = DEMO",
  "gatheredAt": "2026-12-20T00:00:00Z",
  "docdirVersion": "4ff1cdb",
  "contentHash": "sha256:…"
}
```

`contentHash` is the SHA-256 of the list of SHA-256 sums of the downloaded files, sorted by name.
`inputs.json` and `manifest.json` are not part of the build, a download with the same content does not cause a rebuild.

## Modes

* `offline`: the build reads the cache only.
  A missing entry stops the build with a message naming the entry.
* `refresh-missing`: `docdir build` downloads missing Jira entries before the build.
* `refresh`: `docdir build` downloads all Jira entries before the build.

`docdir build --cache-mode MODE` replaces `cache.mode`.
`docdir gather [jira [NAME...]]` downloads all or the given Jira entries.
An entry is replaced after a successful download only.

DOORS is imported only, not gathered:
gathering needs wine, the DOORS client, a license and an X server.
The data is provided by the NixOS service `gather-doors` or a DOORS export.

## External Objects

External objects are images and tables referenced by URL, e.g. `IMG <URL>` in DOORS, see chapter DOORS Import.
They are downloaded into the cache as well:

```toml
[external-objects]
enabled = true                           # default false
dir = "docdir-cache/external-objects"    # default <cache.dir>/external-objects
```

`docdir gather external-objects` builds the export `ext-links` of all documents and sources and downloads each URL once.
The entry contains the files as the NixOS service `gather-external-objects` writes them, plus `manifest.json` with `source`, `gatheredAt`, `docdirVersion` and `contentHash`:

* `<document>.json`: the referenced objects of a document with URL, content type and SHA-256, or the error of the download.
* `objects/<sha256>`: the downloaded files.

The build adds a catalog of the external objects to each document, which resolves the references.
The catalog is contained like a document of `deps`, objects of the catalog of a dependency are not added again.
A missing file stops the build with a message naming the URL.
An object which failed to download is shown as error in the catalog.

`refresh-missing` downloads the external objects if one referenced by a document is not in the cache, `refresh` always.
External objects are downloaded after the Jira entries, as Jira and DOORS data may reference them.

## Credentials

`gather-jira` and the download of external objects read the credentials from the netrc file `NETRC`, default `~/.netrc`:

```
machine jira.example.com login reader password …
```

They are passed to `curl` only and are neither written to the cache nor to the log.
In a CI system the netrc file is created from a secret, e.g. in GitHub Actions:

```yaml
- run: printf 'machine jira.example.com login %s password %s\n' "$USER" "$TOKEN" > "$RUNNER_TEMP/netrc"
  env:
    USER: ${{ secrets.JIRA_USER }}
    TOKEN: ${{ secrets.JIRA_TOKEN }}
- run: docdir build --cache-mode refresh
  env:
    NETRC: ${{ runner.temp }}/netrc
```

## Providing the Cache

The cache is a directory, every way to provide it works:

* Data repository: the NixOS services (`runAndPush`) commit the downloads to a repository, e.g. a branch `data/*`.
  It is checked out as second repository or submodule, `dir` of each source points to it.
* CI cache: a scheduled job runs `docdir gather` and stores `docdir-cache` with `actions/cache` or as Bamboo artifact, the build jobs restore it and build `offline`.
* Download in the build job: `docdir build --cache-mode refresh-missing` or `refresh`.
  The build needs the credentials and network access to Jira.
* Any mounted directory, e.g. a volume of a Docker container, with `cache.dir` pointing to it.
