<xsl:stylesheet version="2.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:dd="http://docdir.esg-gmbh.de"
  exclude-result-prefixes="xhtml dd">
  <xsl:output method="xml" omit-xml-declaration="yes"/>
  <xsl:template match="/">
    <ul>
      <xsl:for-each select="//dd:item">
        <li id="{dd:name}"><xsl:value-of select="string-join((dd:text/xhtml:*[1]/@data-dd-idx, dd:alias, .//xhtml:p[@class = 'notice']), ' ')"/></li>
      </xsl:for-each>
    </ul>
  </xsl:template>
</xsl:stylesheet>
