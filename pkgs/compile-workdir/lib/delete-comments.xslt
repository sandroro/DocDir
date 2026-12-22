<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  version="1.1">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="comment()" />

  <!-- the version of PlantUML: before the root element the SVG is not recognized by "file",
       and the objects would change with each update of PlantUML -->
  <xsl:template match="processing-instruction('plantuml')" />

</xsl:stylesheet>
