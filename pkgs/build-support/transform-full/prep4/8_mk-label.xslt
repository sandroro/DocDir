<xsl:stylesheet
  version="2.0"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:dda="http://docdir.esg-gmbh.de/annotation"
  xmlns:log="http://docdir.esg-gmbh.de/annotation/log"
  xmlns:url-parser="http://url-parser"
  exclude-result-prefixes="url-parser lnk-label-maker"
  xmlns:lnk-label-maker="http://lnk-label-maker">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <xsl:include href="url-parser.xslt"/>
  <xsl:include href="lnk-label-maker.xslt"/>

  <xsl:key name="urn" match="dd:fragment" use="dd:name"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:function name="lnk-label-maker:locatedInSameArticle" as="xs:boolean">
    <xsl:param name="frag1"/>
    <xsl:param name="frag2"/>
    <xsl:sequence select="$frag1/ancestor-or-self::dd:fragment[dd:item/dd:text/xhtml:article][1]/dd:item/dd:name = $frag2/ancestor-or-self::dd:fragment[dd:item/dd:text/xhtml:article][1]/dd:item/dd:name" />
  </xsl:function>

  <xsl:template match="dd:item">
    <xsl:variable name="current_frag" select="ancestor::dd:fragment[1]"/>
    <xsl:variable name="result">
      <xsl:copy>
        <xsl:apply-templates select="@* | node()" />
      </xsl:copy>
    </xsl:variable>
    <xsl:copy-of select="$result"/>
    <xsl:for-each select="$result/dd:item/dd:text//xhtml:a[@data-dd-auto-label='true' and text()='N/A']">
      <dda:annotation>
        <dda:alias>@auto-label-link</dda:alias>
        <!-- point annotation to fragment -->
        <dda:name><xsl:value-of select="$current_frag/dd:item/dd:name" /></dda:name>
        <dda:reference><xsl:value-of select="$current_frag/dd:item/identifier" /></dda:reference>
        <dda:text>
          <xsl:text>Auto-label failed. Link is not a DocDir link or unresolvable: </xsl:text>
          <xsl:value-of select="@href"/>
        </dda:text>
        <dda:meta>
          <log:severity>err</log:severity>
          <log:facility>prep4</log:facility>
        </dda:meta>
      </dda:annotation>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="dd:text//xhtml:a[@data-dd-auto-label='true'] | dda:text//xhtml:a[@data-dd-auto-label='true']">
    <!-- dd:urn:uuid:37bc93ba-44d6-4e70-b790-1d329f90807f?rel=implement -->
    <xsl:variable name="current_frag" select="ancestor::dd:fragment[1]"/>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="data-dd-def">implicit</xsl:attribute>
      <xsl:variable name="hrefParsed"><xsl:sequence select="url-parser:parseURL(@href)"/></xsl:variable>
      <xsl:variable name="hits" select="key('urn', $hrefParsed/url/path[1]/text())"/>
      <xsl:variable name="hits_original" select="$hits[not(@referenced)]"/>
      <xsl:variable name="hits_local" select="$hits[lnk-label-maker:locatedInSameArticle(.,$current_frag)]"/>
      <xsl:choose>
        <xsl:when test="$hits_local">
          <xsl:value-of select="lnk-label-maker:mkLnkLabel($hits_local,true())"/>
        </xsl:when>
        <xsl:when test="$hits_original">
          <xsl:value-of select="lnk-label-maker:mkLnkLabel($hits_original,false())"/>
        </xsl:when>
        <xsl:when test="$hits">
          <!-- TODO: It can happen that hits contains more than one element.
            This problem can only be solved by the author who composes a document.
            An error during deploy1 should be generated, if the original is not
            but more then one reference is part of deploy1.  -->
          <xsl:value-of select="lnk-label-maker:mkLnkLabel($hits[1],false())"/>
        </xsl:when>
        <xsl:otherwise>
          <xsl:text>N/A</xsl:text>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
