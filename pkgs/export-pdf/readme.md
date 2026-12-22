# Export-PDF

## Development

Test your layout with `test.tex`. 

- allow the directory environment with local environment variables: `direnv allow`
- `setup[your format you want to test]` in test.tex
- convert the artwork if necessary: `rsvg-convert --format=pdf --output=docdir.pdf "$ARTWORK"/docdir.svg`
- symbolically link your `setup_<>.tex` file from the subfolders into this folder
- build test.tex via `context test.tex`
- open `test.pdf` with an pdf viewer

Please check in the test.pdf if the layout still looks good. The test.pdf is designed to test a variety of layout formating possibilities.