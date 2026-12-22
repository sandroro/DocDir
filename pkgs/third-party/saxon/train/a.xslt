<!-- loads the usual classes of the DocDir stylesheets for the class data sharing archive -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>
  <xsl:key name="id" match="*" use="@id"/>
  <xsl:variable name="root" select="/"/>
  <xsl:template match="@* | *">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>
  <xsl:template match="text()">
    <xsl:analyze-string select="replace(., '\s+', ' ')" regex="([A-Z]+)-([0-9]+)">
      <xsl:matching-substring>
        <a href="{concat('#', regex-group(1), upper-case(regex-group(2)))}" n="{count(key('id', regex-group(1), $root))}"/>
      </xsl:matching-substring>
      <xsl:non-matching-substring>
        <xsl:value-of select="normalize-space(.)"/>
      </xsl:non-matching-substring>
    </xsl:analyze-string>
  </xsl:template>
</xsl:stylesheet>
