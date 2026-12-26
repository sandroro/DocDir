# DocDir as Vue website

A plugin for DocDir, which writes a document as website with Vue and Vite.
Copy this directory to start your own plugin, e.g. in its own repository.
The interface is described in `doc/DD`, chapter Plugins.

```toml
[[plugins]]
name = "site"
path = "plugins/vue-site"
command = ["node", "build.mjs"]

[documents.Spec]
src = "docs/Spec"
outputs = ["pdf", "site"]

[documents.Spec.site]
title = "Specification"
```

The packages are installed before the build, DocDir builds without network access:

```
npm ci --prefix plugins/vue-site
docdir build
```

The result `dist/Spec/site` needs a web server, browsers do not load it from `file://`.

## Development

```
docdir interface --out docdir-interface
cd plugins/vue-site
DOCDIR_INPUT=../../docdir-interface/Spec npm run dev
```

* `build.mjs`: entry point called by DocDir.
* `convert.mjs`: converts `fragment.full.xml` to `generated/document.json` with one page per article.
* `src/App.vue`: the website, `options` contains the options of the `docdir.toml`.
