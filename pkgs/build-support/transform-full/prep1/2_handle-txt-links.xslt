<xsl:stylesheet
  version="2.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />

  <xsl:key name="textLink" match="xhtml:a" use="@href"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relations">
    <xsl:variable name="item" select=".." />
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <xsl:apply-templates select="../dd:reference" mode="gatherLinks"/>
      <xsl:apply-templates select="../dd:text//xhtml:a[starts-with(@href,'docdir://') and generate-id() = generate-id(key('textLink', @href, $item)[1])]" mode="gatherLinks"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation">
    <xsl:copy>
      <xsl:attribute name="ddsrc">relations</xsl:attribute>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:reference" mode="gatherLinks">
    <xsl:element name="relation" namespace="http://docdir.esg-gmbh.de">
      <xsl:attribute name="ddsrc">reference</xsl:attribute>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:element>
  </xsl:template>

  <xsl:template match="dd:text//xhtml:a[starts-with(@href,'docdir://')]" mode="gatherLinks">
    <xsl:element name="relation" namespace="http://docdir.esg-gmbh.de">
      <xsl:attribute name="ddsrc" >text</xsl:attribute>
      <xsl:attribute name="ddlnklabel" ><xsl:value-of select="."/></xsl:attribute>
      <xsl:value-of select="@href"/>
    </xsl:element>
  </xsl:template>

</xsl:stylesheet>
