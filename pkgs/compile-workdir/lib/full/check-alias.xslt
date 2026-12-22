<?xml version ="1.0" encoding="UTF-8"?>
<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:dda="http://docdir.esg-gmbh.de/annotation"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:log="http://docdir.esg-gmbh.de/annotation/log"
  xmlns:saxon="http://saxon.sf.net/"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />

  <!-- dd:urn:uuid:a56f75c0-4278-4499-8c01-c506d2cf1b6f?rel=implement -->

  <xsl:variable name="root" select="/"/>
  <xsl:key name="article" match="dd:item[dd:text/xhtml:article]" use="dd:alias" />

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dda:annotation">
    <!-- TODO: How to handle multiple automatically created annotations. -->
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>

      <xsl:variable name="msg">
        <xsl:if test="dda:alias = preceding-sibling::dda:annotation/dda:alias">
          <xhtml:p>annotations alias '<xsl:value-of select="dda:alias" />' if not unique in scope of its siblings</xhtml:p>
        </xsl:if>
      </xsl:variable>

      <xsl:if test="$msg != ''">
        <xsl:apply-templates select="." mode="annotation">
          <xsl:with-param name="text">
            <xsl:copy-of select="$msg" />
          </xsl:with-param>
        </xsl:apply-templates>
      </xsl:if>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dda:annotation" mode="annotation" >
    <xsl:param name="text" />
    <dda:annotation>
      <dda:alias>@check-alias</dda:alias>
      <dda:name><xsl:value-of select="dda:name" /></dda:name>
      <dda:reference>
        <xsl:text>docdir:///</xsl:text>
        <xsl:value-of select= "parent::dd:fragment/dd:name"/>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="local-name()"/>
        <xsl:text>?rev=</xsl:text>
        <xsl:value-of select="@rev"/>
      </dda:reference>
      <dda:text><xsl:copy-of select="$text"/></dda:text>
      <dda:meta>
        <log:severity>crit</log:severity>
        <log:facility>full</log:facility>
      </dda:meta>
    </dda:annotation>
  </xsl:template>

  <xsl:template match="dd:fragment">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>

      <xsl:choose>

        <xsl:when test="dd:item/dd:aliasScope = 'article'">

          <xsl:variable name="msg">
            <xsl:variable name="alias" select="dd:item/dd:alias" />
            <xsl:variable name="article" select="ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]" />
            <xsl:variable name="sameAlias" select="$article//dd:item[dd:alias = $alias]" />
            <xsl:if test="count($sameAlias) != 1">
              <xhtml:p>items alias '<xsl:value-of select="dd:item/dd:alias" />' is not unique (<xsl:value-of select="count($sameAlias)" /> definitions) in the scope of its article '<xsl:value-of select="$article/dd:item/dd:alias" />'</xhtml:p>
            </xsl:if>
          </xsl:variable>

          <xsl:if test="$msg != ''">
            <xsl:apply-templates select="." mode="annotation">
              <xsl:with-param name="text">
                <xsl:copy-of select="$msg"></xsl:copy-of>
              </xsl:with-param>
            </xsl:apply-templates>
          </xsl:if>

        </xsl:when>

        <xsl:otherwise>

          <xsl:variable name="msg">
            <xsl:if test="dd:item/dd:alias = preceding-sibling::dd:fragment/dd:item/dd:alias">
              <xhtml:p>items alias '<xsl:value-of select="dd:item/dd:alias" />' is not unique in scope of its siblings</xhtml:p>
            </xsl:if>
          </xsl:variable>

          <xsl:if test="$msg != ''">
            <xsl:apply-templates select="." mode="annotation">
              <xsl:with-param name="text">
                <xsl:copy-of select="$msg"></xsl:copy-of>
              </xsl:with-param>
            </xsl:apply-templates>
          </xsl:if>

        </xsl:otherwise>

      </xsl:choose>

    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment" mode ="annotation">
    <xsl:param name="text" />
    <dda:annotation>
      <dda:alias>@check-alias</dda:alias>
      <dda:name><xsl:value-of select="dd:name" /></dda:name>
      <dda:reference>
        <xsl:text>docdir:///</xsl:text>
        <xsl:value-of select= "dd:name"/>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="local-name()"/>
        <xsl:text>?rev=</xsl:text>
        <xsl:value-of select="@rev"/>
      </dda:reference>
      <dda:text><xsl:copy-of select="$text"/></dda:text>
      <dda:meta>
        <log:severity>crit</log:severity>
        <log:facility>full</log:facility>
      </dda:meta>
    </dda:annotation>
  </xsl:template>

  <xsl:template match="dd:item">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>

      <xsl:variable name="articles" select="key('article', dd:alias, $root)" />

      <xsl:if test="count($articles) > 1">
        <xsl:apply-templates select="." mode="annotation">
          <xsl:with-param name="text">
            <xhtml:p>articles alias '<xsl:value-of select="dd:alias" />' is not unique in scope of all articles aliases</xhtml:p>
          </xsl:with-param>
        </xsl:apply-templates>
      </xsl:if>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:item" mode ="annotation">
    <xsl:param name="text" />
    <dda:annotation>
      <dda:alias>@@check-alias</dda:alias>
      <dda:name><xsl:value-of select="parent::dd:fragment/dd:name" /></dda:name>
      <dda:reference>
        <xsl:text>docdir:///</xsl:text>
        <xsl:value-of select= "parent::dd:fragment/dd:name"/>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="local-name()"/>
        <xsl:text>?rev=</xsl:text>
        <xsl:value-of select="@rev"/>
      </dda:reference>
      <dda:text><xsl:copy-of select="$text"/></dda:text>
      <dda:meta>
        <log:severity>crit</log:severity>
        <log:facility>full</log:facility>
      </dda:meta>
    </dda:annotation>
  </xsl:template>
</xsl:stylesheet>
