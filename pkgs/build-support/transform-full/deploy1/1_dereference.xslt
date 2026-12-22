<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  version="1.1">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <!-- dd:urn:uuid:6fee46b4-34df-47b4-a99e-131280567647?rel=implement -->

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:key name="lookup" match="dd:fragment" use="dd:name" />

  <xsl:template match="dd:fragment[dd:item/dd:reference/url/path]/dd:subfragments">
    <xsl:variable name="urn" select="../dd:item/dd:reference/url/path[1]" />
    <xsl:variable name="type" select="../dd:item/dd:reference/url/path[2]" />
    <xsl:variable name="hit" select="key('lookup', $urn)" />
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <xsl:choose>
        <xsl:when test="$type = 'fragment'">
          <xsl:apply-templates select="$hit" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="$hit/dd:subfragments/dd:fragment" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
