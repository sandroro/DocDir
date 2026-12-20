<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:exsl="http://exslt.org/common"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:dda="http://docdir.esg-gmbh.de/annotation"
  xmlns:log="http://docdir.esg-gmbh.de/annotation/log"
  xmlns:glo="http://docdir.esg-gmbh.de/glossary"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>
  <xsl:include href="project.xslt" />

  <xsl:key name="abbr" match="dd:relation[url/query/rel = 'glo-abbr']" use="url/path[1]" />
  <xsl:key name="lookup" match="dd:item" use="dd:name" />
  <xsl:key name="glo" match="glo:abbr" use="text()" />
  <xsl:variable name="regexMeta" select="'([.\[\]\\|\-^$?*+{}()])'" />

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:item">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <xsl:apply-templates select="dd:relations/dd:relation" mode="check" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation" mode="check" priority="-1" />

  <xsl:template match="dd:relation[@ddsrc='relations' and not(url/query/dir/text() = 'inverse')]" mode="check" >
    <xsl:variable name="msg">
      <xsl:if test="@ddsrc!='text' and not(url/query/rel)" >
        <!-- dd:urn:uuid:db0ff2be-6a2c-4700-82c5-52227c078f26?rel=verify -->
        <xhtml:p>Relation has no <xhtml:code>rel</xhtml:code> type defined!</xhtml:p>
      </xsl:if>
      <xsl:if test="boolean(url/query/rev) and string-length(url/query/rev/text()) != 64" >
        <!-- dd:urn:uuid:22a40e6e-9d77-419d-bf57-e8149cd55d40?rel=verify -->
        <xhtml:p>Relation has no valid <xhtml:code>rev</xhtml:code>! Please use the complete SHA256 value.</xhtml:p>
      </xsl:if>
      <xsl:apply-templates select="." mode="relation-check-msg" />
    </xsl:variable>
    <xsl:if test="count(exsl:node-set($msg)/*) &gt; 0" >
      <xsl:apply-templates select="." mode="annotation">
        <xsl:with-param name="text">
          <xsl:copy-of select="$msg" />
        </xsl:with-param>
      </xsl:apply-templates>
    </xsl:if>
  </xsl:template>

  <xsl:template match="dd:relation" mode="relation-check-msg" priority="-1" />

  <xsl:template match="dd:relation" mode="annotation" >
    <xsl:param name="text" />
    <xsl:param name="severity" select="'err'" />
    <dda:annotation>
      <dda:alias>@@check-relations</dda:alias>
      <!-- point annotation to fragment -->
      <dda:name><xsl:value-of select="parent::dd:relations/parent::dd:item/dd:name" /></dda:name>
      <dda:reference><xsl:value-of select="parent::dd:relations/parent::dd:item/identifier" /></dda:reference>
      <dda:text>
        <xhtml:a>
          <xsl:attribute name="href">
            <xsl:value-of select="if (dest/available = 'true') then raw else ''" />
          </xsl:attribute>
          <xsl:value-of select="if (dest/available = 'true') then dest/label else raw" />
        </xhtml:a><xhtml:br />
        <xsl:copy-of select="$text"/>
      </dda:text>
      <dda:meta>
        <log:severity><xsl:value-of select="$severity" /></log:severity>
        <log:facility>prep3</log:facility>
      </dda:meta>
    </dda:annotation>
  </xsl:template>

  <xsl:template match="dd:relation[@ddsrc='prep1' and url/query/rel = ('glo-abbr', 'glo-term') and not(url/query/dir/text() = 'inverse')]" mode="check" >
    <xsl:variable name="article" select="ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]" />
    <xsl:variable name="glo" select="key('lookup',url/path[1])" />
    <xsl:if test="url/query/rel = 'glo-abbr' and number(url/query/best) > 0 and key('abbr', url/path[1], $article)[1] is current()">
      <!-- term and abbreviation are literal text: escape regex meta characters (e.g. C++) -->
      <xsl:variable name="regex" select="concat(replace($glo/dd:meta/glo:term, $regexMeta, '\\$1'), '&quot;?\s\(', replace($glo/dd:meta/glo:abbr, $regexMeta, '\\$1'), '\)')" />
      <xsl:if test="count(parent::dd:relations/parent::dd:item/dd:text/descendant-or-self::text()[matches(.,$regex,'i')]) = 0">
        <xsl:apply-templates select="." mode="annotation">
          <xsl:with-param name="text">
            <!-- dd:urn:uuid:9ee5feff-d175-4c69-842f-2a1567e969f5?rel=implement -->
            <xsl:text>First occurrence of abbreviation, but without term: </xsl:text>
            <xsl:value-of select="$glo/dd:meta/glo:abbr" /><xhtml:br />
            <xsl:text>Suggestion: </xsl:text>
            <xsl:value-of select="concat($glo/dd:meta/glo:term, ' (', $glo/dd:meta/glo:abbr, ')')" />
          </xsl:with-param>
          <xsl:with-param name="severity" select="'warning'" />
        </xsl:apply-templates>
      </xsl:if>
    </xsl:if>
    <xsl:if test="$glo/language = ancestor::dd:item/language and (number(url/query/lang) > number(url/query/best) or number(url/query/best) > 1)">
      <xsl:apply-templates select="." mode="annotation">
        <xsl:with-param name="text">
          <xsl:text>Ambiguous glossary entry found for: &quot;</xsl:text>
            <xsl:value-of select="$glo/dd:meta/glo:abbr" />
          <xsl:text>&quot;. All found entries with the same nearest (=highest) distance are used for auto-generated glossary. Distance: </xsl:text>
          <xsl:value-of select="url/query/distance" />
        </xsl:with-param>
        <xsl:with-param name="severity" select="if (url/query/best > 1) then 'err' else 'warning'" />
      </xsl:apply-templates>
    </xsl:if>
    <xsl:if test="url/query/count > 0 and url/query/lang = 0">
      <xsl:apply-templates select="." mode="annotation">
        <xsl:with-param name="text">
          <xsl:text>Possible missing glossary entry found for: &quot;</xsl:text>
          <xsl:value-of select="$glo/dd:meta/glo:abbr" />
          <xsl:text>&quot;. Other language defines an entry: </xsl:text>
          <xsl:value-of select="$glo/language" />
        </xsl:with-param>
        <xsl:with-param name="severity" select="if (url/query/best > 1) then 'err' else 'warning'" />
      </xsl:apply-templates>
    </xsl:if>
  </xsl:template>

  <xsl:template match="dda:annotation[contains(dda:alias, 'MORFOLOGIK')]/dda:meta/log:severity">
    <xsl:variable name="finding" select="parent::dda:meta/parent::dda:annotation/dda:text/descendant-or-self::xhtml:span[@class='highlight']/text()" />
    <xsl:copy>
      <xsl:value-of select="if ((count(key('glo', $finding)) +
                                (if (ends-with($finding, 's')) then count(key('glo',substring($finding,1,string-length($finding)-1))) else 0)) > 0)
                            then 'debug' else 'warning'" />
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
