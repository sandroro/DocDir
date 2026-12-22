<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <!-- dd:urn:uuid:4b8a6a09-eb39-4f29-8c2d-469ea3622bd0?rel=implement -->

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:param name="view" select="''" />
    <xsl:copy>
      <xsl:apply-templates select="@* | node()">
        <xsl:with-param name="view" select="$view" />
      </xsl:apply-templates>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment[dd:item/dd:reference/url/path]/dd:subfragments">
    <xsl:variable name="view" select="../dd:item/dd:reference/url/query/view/text()" />
    <xsl:copy>
      <xsl:apply-templates select="@* | node()">
        <xsl:with-param name="view" select="$view" />
      </xsl:apply-templates>
    </xsl:copy>
    <xsl:if test="$view">
      <xsl:variable name="findings">
        <xsl:for-each select=".//dd:fragment[not(dd:item/dd:meta/dd:view)]/dd:subfragments">
          <xsl:variable name="hidden" select=".//dd:fragment[dd:item/dd:meta/dd:view = $view]"/>
          <xsl:if test="$hidden">
            <xsl:text>- </xsl:text><xsl:value-of select="dd:name" /><xsl:text> hides </xsl:text><xsl:value-of select="count($hidden)" /><xsl:text> siblings&#10;</xsl:text>
          </xsl:if>
        </xsl:for-each>
      </xsl:variable>
      <xsl:if test="$findings != ''">
        <xsl:message terminate="yes">Following findings have been found at
<xsl:value-of select="dd:name" /> for view <xsl:value-of select="$view" /> and reference
'<xsl:value-of select="../dd:item/dd:reference/raw" />':
<xsl:value-of select="$findings" /></xsl:message>
      </xsl:if>
    </xsl:if>
  </xsl:template>

  <xsl:template match="dd:fragment">
    <xsl:param name="view" select="''" />
    <xsl:if test="not($view) or dd:item/dd:meta/dd:view = $view">
      <xsl:copy>
        <xsl:apply-templates select="@* | node()">
          <xsl:with-param name="view" select="$view" />
        </xsl:apply-templates>
      </xsl:copy>
    </xsl:if>
  </xsl:template>
</xsl:stylesheet>
