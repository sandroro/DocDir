<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:svg="http://www.w3.org/2000/svg"
  version="1.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <!-- the width is 100%, which enlarges small diagrams: use the size of the diagram -->
  <xsl:template match="/svg:svg[@width = '100%' and @viewBox]">
    <xsl:variable name="size" select="substring-after(substring-after(normalize-space(@viewBox), ' '), ' ')"/>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="width"><xsl:value-of select="substring-before($size, ' ')"/></xsl:attribute>
      <xsl:attribute name="height"><xsl:value-of select="substring-after($size, ' ')"/></xsl:attribute>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>

  <!-- each word is a tspan with a leading space, rsvg-convert would remove the space -->
  <xsl:template match="svg:text">
    <xsl:copy>
      <xsl:attribute name="xml:space">preserve</xsl:attribute>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <!-- Mermaid needs HTML for formulas, without HTML their source is the text -->
  <xsl:template match="svg:text[contains(substring-after(., '$$'), '$$')]" priority="1">
    <xsl:message terminate="yes">
      <xsl:text>formulas are not supported in Mermaid diagrams: </xsl:text>
      <xsl:value-of select="normalize-space(.)"/>
    </xsl:message>
  </xsl:template>

  <!-- rsvg-convert ignores HTML, the text would be missing in the PDF -->
  <xsl:template match="svg:foreignObject">
    <xsl:message terminate="yes">
      <xsl:text>this Mermaid diagram contains HTML, which is not supported: </xsl:text>
      <xsl:value-of select="normalize-space(.)"/>
    </xsl:message>
  </xsl:template>

</xsl:stylesheet>
