# Saxon-HE of nixpkgs on docdir.jre, with the command saxon for DocDir
{ saxon-he
, jre
, lib
}:
(saxon-he.override { inherit jre; }).overrideAttrs (old: {
  postInstall = (old.postInstall or "") + ''
    # the test and XQJ jars and the documentation are not used
    rm $out/share/java/saxon-he-test-*.jar $out/share/java/saxon-he-xqj-*.jar
    rm -r $out/share/doc
    makeWrapper ${jre}/bin/java $out/bin/saxon \
      --add-flags "-Xmx3g -jar $out/share/java/saxon-he-${old.version}.jar"
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    echo '<a/>' > in.xml
    echo '<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="2.0"><xsl:template match="/"><b/></xsl:template></xsl:stylesheet>' > in.xslt
    $out/bin/saxon -warnings:fatal in.xml in.xslt | grep -q '<b/>'
  '';
  meta = old.meta // { mainProgram = "saxon"; };
})
