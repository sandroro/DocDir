# PDF Export

The following chapters describe the export process from DocDir data in XML format to a PDF document.
For rendering the DocDir data into PDF, [ConTeXt Mark IV (MkIV)](https://wiki.contextgarden.net/Mark_IV) is used.
ConTeXt MkIV provides an infrastructure based on [LuaTeX](https://wiki.contextgarden.net/LuaTeX) to handle XML.
Since TeX Live 2023, `context` runs the successor LMTX by default, so MkIV is selected with `context --luatex`.
The templates avoid what LMTX dropped: the artwork is installed as PDF files beside the templates (`docdir.pdf`) instead of memory streams, and `\MPvar` values are always set.
The format of MkIV and the font database are part of the package `texlive-context`, each build has its own font cache.
Parallel builds therefore do not write common files, also without the sandbox of Nix as in the Docker image.
SVG figures are converted to PDF with `rsvg-convert` of librsvg, ConTeXt would use Inkscape.
The converter of ConTeXt is replaced in `preamble.tex`.
