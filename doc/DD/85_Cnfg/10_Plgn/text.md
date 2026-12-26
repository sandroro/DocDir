# Plugins

A plugin is a program which runs as stage of the pipeline.
It writes an additional output, e.g. a website, or changes the document for all following stages.
Plugins are developed independently of DocDir, e.g. in their own repository, and registered in the `docdir.toml`:

```toml
[[plugins]]
name = "site"
path = "plugins/vue-site"
command = ["node", "build.mjs"]

[[plugins]]
name = "notice"
path = "plugins/notice"
command = ["python3", "notice.py"]
after = "prep1"

# options for all documents
[site]
theme = "corporate"

[documents.Spec]
src = "docs/Spec"
outputs = ["pdf", "site"]
transforms = ["notice"]

# options of a document
[documents.Spec.site]
title = "Specification"
```

Keys of a plugin:

* `name`: name of the plugin, used in `outputs` or `transforms` and for its options.
  Names of DocDir, e.g. `pdf`, are not allowed.
* `path`: directory of the plugin, relative to the `docdir.toml`.
* `command`: program with its arguments as list, run in a writable copy of `path`.
* `after`: the stage whose output the plugin reads: `full`, `prep1`, `prep2`, `prep3` or `prep4` (default).

The use in a document decides what a plugin does:

* `outputs`: the plugin writes an output like `pdf` and `html`, it is copied to `<out>/<document>/<plugin>/`.
* `transforms`: the plugin writes a changed document, which replaces the output of its stage for all following stages and outputs.
  Plugins of the same stage run in the order of the list, plugins in `outputs` read the result.
  `transforms` in the top level is the default for all documents.

A plugin is used either in `outputs` or in `transforms` of a document.
A collection is built from the working directories of its dependencies, their `transforms` do not apply to it.
Sources can use plugins in `outputs` only.

The options are any keys in the table named like the plugin.
The options of a document replace the options of the top level key by key.

## Interface

The command gets its input by environment variables:

* `DOCDIR_INPUT`: directory with the document `fragment.full.xml` and the files referenced by it in `objects/`, read-only.
* `DOCDIR_OUT`: existing, empty directory for the result.
* `DOCDIR_OPTIONS`: JSON file with the options.
* `DOCDIR_SCHEMA`: directory with the schema of `fragment.full.xml`.
* `DOCDIR_DOCUMENT`: name of the document.
* `DOCDIR_STAGE`: the stage of `after`.
* `DOCDIR_INTERFACE`: version of the interface, `1`.

An exit status other than 0 stops the build.
A plugin in `outputs` has to write at least one file.
A plugin in `transforms` has to write `fragment.full.xml`, files in `objects/` are added to those of the document.
Its result is validated against the schema of the stage.

The schema is written in RELAX NG as all schemas of DocDir: `interface.rnc` in the compact syntax with its includes, and `interface.rng`, the same schema as one XML file for other validators.
It contains the schemas of the document (`schemas`).
Templates of `prep2`, `prep3` and `prep4` may add elements which it does not describe.

* `full`, `prep1`: relations and references are `docdir:///` URLs.
* `prep2`, `prep3`: the URLs are parsed and resolved (`raw`, `url` and `dest`), `alias-path`, `identifier` and `language` are added.
* `prep4`: numbers (`data-dd-*` attributes), labels of links and the text as `markdown` are added.

XML allows any namespace prefix, e.g. `xhtml:img`, elements have to be compared by namespace and local name.
The subfragments of a fragment belong to the element with `data-dd-placeholder="subfragments"` of its text.

The version is increased if existing plugins have to be adapted.
Additional elements do not increase it, plugins should ignore elements they do not know.

## Traceability of Changes

The stages of DocDir prove with an inverse transformation that they lose nothing, a plugin in `transforms` has none.
Therefore its result is compared with its input.

These changes stop the build:

* Fragments, items, subfragments or annotations with a revision (`rev`) are removed, moved or get another name, alias or revision.
* Relations or references of the source are removed, changed or added.
  Generated relations are allowed, they are marked with `ddsrc="prep1"`.
* Added fragments use a name which exists already.
* Annotations of other plugins are removed.

Texts, objects, meta data and numbers may be changed and fragments without `rev` may be added.
These items get the annotation `@plugin-<name>` with the severity `warning`: it is shown in the HTML output and, for plugins up to `prep3`, in the output `log-annotations`.
The build log contains the number of changed items.

The revision of a changed item is still the one of the source, it does not identify the changed text.
For changes which have to be traceable, the source has to be changed.
Plugins in `outputs` only read the document.

## Tools

Plugins can use Node.js, Python 3, Saxon (`saxon INPUT XSLT`), `jq`, `xmllint`, `xsltproc`, `rnv` and the usual tools of a shell.
There is no network access: packages, e.g. `node_modules`, have to be part of the directory of the plugin.
The directory may be ignored by Git, only `.git` is not copied.
Results should depend on the input only, they are not built again if nothing changed.

A plugin runs with the rights of the build.
In the Docker image this is root without a sandbox, with access to the workspace and to the netrc file if one is mounted.
Therefore only trusted plugins should be used, those of other repositories with a fixed commit.

## Development

`docdir interface` writes the input of a plugin and its schema to `docdir-interface/<document>/`:

```
docdir interface --config docdir.toml --stage prep4 --out docdir-interface
DOCDIR_INPUT=docdir-interface/Spec DOCDIR_OUT=/tmp/site node plugins/vue-site/build.mjs
```

`examples/vue-site` of the DocDir repository is a plugin which writes a website with Vue, a template for own plugins.

In GitHub Actions a plugin of another repository is checked out before the action runs, the action needs no further inputs:

```yaml
- uses: actions/checkout@v7
  with:
    persist-credentials: false
- uses: actions/checkout@v7
  with:
    repository: example/docdir-vue-site
    ref: <commit>
    path: plugins/vue-site
    persist-credentials: false
- run: npm ci --prefix plugins/vue-site
- uses: sandroro/DocDir@v1
```
