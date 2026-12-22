<xsl:stylesheet
  version="2.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns="http://www.w3.org/1999/xhtml"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:url-parser="http://url-parser"
  exclude-result-prefixes="url-parser">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <xsl:include href="url-parser.xslt"/>

  <xsl:key name="urn" match="dd:relation" use="url-parser:parseURL(text())[2]/path[1]"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relations">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <xsl:apply-templates select="key('urn', parent::dd:item/dd:name/text())" mode="inv"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation" mode="inv">
    <xsl:variable name="item" select="parent::dd:relations/parent::dd:item" />
    <xsl:variable name="url"><xsl:sequence select="url-parser:parseURL(text())" /></xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@ddsrc"/>
      <xsl:value-of select="concat('docdir:///', $item/dd:name, '/fragment?dir=inverse')"/>
      <xsl:if test="$url/url/query/rel">
        <xsl:value-of select="concat('&amp;rel=', $url/url/query/rel/text())"/>
      </xsl:if>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
