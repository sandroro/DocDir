# Saxon-HE of nixpkgs on docdir.jre, with the commands saxon and saxon-chain for DocDir
{ saxon-he
, jre
, lib
, zip
}:
(saxon-he.override { inherit jre; }).overrideAttrs (old: {
  nativeBuildInputs = old.nativeBuildInputs ++ [ zip ];
  postInstall = (old.postInstall or "") + ''
    # the test and XQJ jars and the documentation are not used
    rm $out/share/java/saxon-he-test-*.jar $out/share/java/saxon-he-xqj-*.jar
    rm -r $out/share/doc

    # Each stage starts Saxon several times, the start dominates small documents.
    # Without the signature the JVM neither verifies the jar nor skips it for class data sharing (CDS).
    jar=$out/share/java/saxon-he-${old.version}.jar
    chmod u+w $jar
    zip -q -d $jar 'META-INF/*.SF' 'META-INF/*.RSA'
    chmod a-w $jar
    # CDS checks the time of the jars, the store sets it to 1
    find $out/share/java -name '*.jar' -exec touch --date=@1 {} +
    # the archive of the classes loaded by typical stylesheets, the classpath must be the same at run time
    jsa=$out/share/java/saxon.jsa
    ${jre}/bin/java -XX:ArchiveClassesAtExit=$jsa -Xlog:cds=info:file=cds.log -jar $jar -warnings:fatal \
      ${./train/in.xml} ${./chain.xslt} chain="file://${./train/a.xslt} file://${./train/b.xslt}" > /dev/null
    test -s $jsa || { grep -v 'Skipping' cds.log; exit 1; }

    # warnings of the JVM go to stdout by default, into the result
    makeWrapper ${jre}/bin/java $out/bin/saxon \
      --add-flags "-Xmx3g -XX:SharedArchiveFile=$jsa -Xlog:all=warning:stderr -jar $jar"

    # saxon-chain INPUT XSLT... runs the stylesheets one after another in one Java process
    install -Dm444 ${./chain.xslt} $out/share/xslt/chain.xslt
    cat > $out/bin/saxon-chain <<EOF
    #!$SHELL
    set -eu
    in=\$1
    shift
    chain=
    for xslt in "\$@"; do
      chain="\$chain file://\$(realpath "\$xslt")"
    done
    exec $out/bin/saxon -warnings:fatal "\$in" $out/share/xslt/chain.xslt chain="\$chain"
    EOF
    chmod +x $out/bin/saxon-chain
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    echo '<a/>' > in.xml
    echo '<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"><xsl:template match="/"><b/></xsl:template></xsl:stylesheet>' > in.xslt
    $out/bin/saxon -warnings:fatal in.xml in.xslt | grep -q '<b/>'
    echo '<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"><xsl:template match="b"><c/></xsl:template></xsl:stylesheet>' > in2.xslt
    test "$($out/bin/saxon-chain in.xml in.xslt in2.xslt)" = '<c/>'
  '';
  meta = old.meta // { mainProgram = "saxon"; };
})
