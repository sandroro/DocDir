<!-- runs the stylesheets of $chain one after another in one Java process, each on the result of the previous one -->
<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  version="3.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>
  <!-- URIs of the stylesheets, separated by spaces -->
  <xsl:param name="chain" as="xs:string" required="yes"/>
  <xsl:template match="/">
    <xsl:sequence select="fold-left(tokenize($chain), ., function($doc, $xslt) {
      transform(map { 'stylesheet-location': $xslt, 'source-node': $doc })?output
    })"/>
  </xsl:template>
</xsl:stylesheet>
