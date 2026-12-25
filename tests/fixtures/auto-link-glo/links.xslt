<!-- one line per item with the items its text is linked to -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:dd="http://docdir.esg-gmbh.de" version="2.0">
  <xsl:output method="text"/>
  <xsl:template match="/">
    <xsl:for-each select="//dd:item[not(starts-with(dd:name, 'glo'))]">
      <xsl:value-of select="concat(dd:name, ':', string-join(for $r in dd:relations/dd:relation return concat(' ', tokenize($r, '/')[4]), ''), '&#10;')"/>
    </xsl:for-each>
  </xsl:template>
</xsl:stylesheet>
