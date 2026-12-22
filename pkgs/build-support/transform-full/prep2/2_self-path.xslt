<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:self-path-maker="http://self-path-maker"
  exclude-result-prefixes="self-path-maker"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <xsl:include href="self-path-maker.xslt"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:subfragments | dd:item | dd:fragment">
    <xsl:variable name="urn" select="dd:name/text()" />
    <xsl:variable name="type" select="name()" />
    <xsl:variable name="hit" select="dd:name/ancestor::dd:fragment[1]" />
    <xsl:variable name="lang" select="ancestor-or-self::dd:fragment[dd:item/dd:meta/dd:language][1]/dd:item/dd:meta/dd:language" />
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <xsl:sequence select="self-path-maker:mkAliasPath($hit)"/>
      <identifier>
        <xsl:text>docdir:///</xsl:text>
        <xsl:value-of select="$urn"/>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="$type"/>
        <xsl:text>?rev=</xsl:text>
        <xsl:value-of select="@rev"/>
      </identifier>
      <language>
        <xsl:value-of select="if ($lang) then $lang else 'en_US'" />
      </language>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
