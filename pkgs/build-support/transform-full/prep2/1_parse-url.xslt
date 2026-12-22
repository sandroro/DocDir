<xsl:stylesheet
  version="2.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:url-parser="http://url-parser"
  exclude-result-prefixes="url-parser">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <xsl:include href="url-parser.xslt"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation | dd:reference">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:sequence select="url-parser:parseURL(.)"/>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
