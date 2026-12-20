# Golden Tests

Golden tests compare the output of DocDir with files checked into `tests/golden`.
Every change of the output is visible in the pull request.

The output is converted to text files before it is compared:

* XML is formatted with `xmllint --format`.
* PDF is compared by its page count (`pdfinfo`) and its text (`pdftotext -layout`).
* HTML files are compared as they are.
* Nix store paths are replaced by `/nix/store/HASH-`.

Tested are the documents of `doc/examples`, stage `full`, stage `prep4`, HTML and PDF, as well as the Jira and DOORS importer.
`examples.collection` covers cross-document references.

If a change of the output is intended, the golden files are updated with:

```
nix run .#update-golden
```

The changed golden files are committed together with the change that causes them.
