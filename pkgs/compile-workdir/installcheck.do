exec>&2
export PATH="$out/bin:$PATH"
cd test
docdir-install
redo all
mkdir ../install
find . \( -name '*.xml' -or -name object \) -exec cp --parents -t ../install {} +
find . -name '*.xml' -exec jing -c $DOCDIR_CORE_LIB/docdir.rnc {} +
diff -r ../install ../fixtures

# a Mermaid diagram which can not be displayed is an error
mkdir -p ../error/{Syntax,Formula}
cd ../error
docdir-install
echo 'flowchart LR --> [' > Syntax/object.mermaid
printf '%s\n' 'flowchart LR' 'a["$$x^2$$"]' > Formula/object.mermaid
if redo Syntax/object 2> syntax.log; then exit 1; fi
grep 'Parse error' syntax.log
if redo Formula/object 2> formula.log; then exit 1; fi
grep 'formulas are not supported' formula.log
echo '<svg xmlns="http://www.w3.org/2000/svg"><foreignObject>text</foreignObject></svg>' > html.svg
if xsltproc "$out"/lib/docdir-compile-workdir/mermaid.xslt html.svg 2> html.log; then exit 1; fi
grep 'contains HTML' html.log

# an object is built again if and only if its source changes, in a new redo environment
(
  unset ${!REDO@} MAKEFLAGS
  export IN_NIX_SHELL=impure
  cd "$(mktemp -d)"
  docdir-install
  mkdir Dot Pikchr Svg Gen
  echo 'digraph { one }' > Dot/object.dot
  echo 'box "one"' > Pikchr/object.pikchr
  echo '<svg>one</svg>' > Svg/object.svg
  # a do-file of the document creates the source
  echo 'printf "%s\n" @startuml "one -> b" @enduml' > Gen/object.plantuml.do
  objects='Dot/object Pikchr/object Svg/object Gen/object'
  redo-ifchange $objects
  grep one $objects > /dev/null
  stat -c '%n %i %y' $objects > before
  redo-ifchange $objects
  stat -c '%n %i %y' $objects | diff before -
  sed -i s/one/two/ Dot/object.dot Pikchr/object.pikchr Svg/object.svg Gen/object.plantuml.do
  redo-ifchange $objects
  for o in $objects; do grep -q two $o; done
  # a preferred source is added
  echo 'digraph { three }' > Svg/object.dot
  redo-ifchange Svg/object
  grep -q three Svg/object
)
