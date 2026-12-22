<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>
  <xsl:template match="/">
    <r>
      <xsl:for-each-group select="//a" group-by="@href">
        <xsl:sort select="current-grouping-key()"/>
        <g k="{current-grouping-key()}" n="{format-number(count(current-group()), '#0')}" s="{string-join(distinct-values(current-group()/@n), ',')}"/>
      </xsl:for-each-group>
    </r>
  </xsl:template>
</xsl:stylesheet>
