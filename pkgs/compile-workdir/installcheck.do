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
