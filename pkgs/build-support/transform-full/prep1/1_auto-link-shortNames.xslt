<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns="http://www.w3.org/1999/xhtml"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:saxon="http://saxon.sf.net/"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />

  <xsl:variable name="root" select="/"/>
  <xsl:key name="shortName" match="dd:item" use="dd:meta/dd:shortName"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:text//*/text()[not(../local-name()='a')] | dd:text/text()">
    <xsl:variable name="self" select="ancestor::dd:item[1]"/>
    <xsl:analyze-string select="." regex="{'\w[\w\-]+'}">
      <xsl:matching-substring>
        <xsl:variable name="hit" select="$root/key('shortName', regex-group(0))[1]" />
        <xsl:choose>
          <xsl:when test="$hit and $hit != $self">
            <a>
              <xsl:attribute name="href">
                <xsl:value-of select="concat('docdir:///', $hit/dd:name, '/fragment?def=implicit')"/>
              </xsl:attribute>
              <xsl:value-of select="regex-group(0)"/>
            </a>
          </xsl:when>
          <xsl:otherwise>
            <!-- value-of string! copy-of produces unwanted whitespace when joining two text-nodes -->
            <xsl:value-of select="regex-group(0)"/>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:matching-substring>
      <xsl:non-matching-substring>
        <xsl:copy-of select="."/>
      </xsl:non-matching-substring>
    </xsl:analyze-string>
  </xsl:template>

</xsl:stylesheet>
