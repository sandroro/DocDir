install -D -t $out/bin docdir-export-pdf
mkdir $out/lib
cp -t $out/lib document.xslt preamble.tex docdir.tex setup_dddefault.tex

# the artwork as PDF files, e.g. docdir.pdf
for img in "$ARTWORK"/*.svg; do
  BASE=$(basename "$img")
  rsvg-convert --format=pdf --output="$out/lib/${BASE%%.*}.pdf" "$img"
done
