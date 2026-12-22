<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:glo="http://docdir.esg-gmbh.de/glossary"
  xmlns:saxon="http://saxon.sf.net/"
  exclude-result-prefixes="saxon"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <!-- dd:urn:uuid:9ee5feff-d175-4c69-842f-2a1567e969f5?rel=implement -->

  <xsl:function name="dd:language" as="xs:string">
    <xsl:param name="start" />
    <xsl:sequence select="($start/ancestor-or-self::dd:fragment[dd:item/dd:meta/dd:language][1]/dd:item/dd:meta/dd:language/text(), 'en_US')[1]" />
  </xsl:function>

  <xsl:function name="dd:articles" as="node()*">
    <xsl:param name="start" />
    <xsl:sequence select="$start/ancestor-or-self::dd:fragment[dd:item/dd:text/xhtml:article]" />
  </xsl:function>

  <xsl:variable name="root" select="/"/>

  <xsl:variable name="abbrs">
    <xsl:apply-templates select="//glo:*[contains(' abbr term ', concat(' ', local-name(), ' '))]" mode="regex">
      <xsl:sort select="string-length(.)" data-type="number" order="descending" />
    </xsl:apply-templates>
  </xsl:variable>

  <xsl:variable name="abbrsRegex" select="concat('(^|[^\w_\-])(',string-join(distinct-values($abbrs//text()), '|'),')s?([^\w_\-]|$)')" />

  <xsl:key name="abbr" match="dd:item[dd:meta/glo:abbr]" use="dd:meta/glo:abbr"/>
  <xsl:key name="term" match="dd:item[dd:meta/glo:desc]" use="lower-case(dd:meta/glo:term)"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:item" mode="hit">
    <xsl:param name="self" />
    <xsl:variable name="intersectCount" select="count(dd:articles(.) intersect dd:articles($self))"/>
    <xsl:variable name="lang" select="dd:language(.)" />
    <xsl:copy>
      <xsl:apply-templates select="dd:name" />
      <distance>
        <xsl:value-of select="$intersectCount"/>
      </distance>
      <language>
        <xsl:value-of select="$lang"/>
      </language>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="glo:*" mode="regex">
    <xsl:copy>
      <!-- escape for regex use -->
      <!-- see also http://www.xqueryfunctions.com/xq/functx_escape-for-regex.html -->
      <xsl:sequence select="replace(./text(),'(\.|\[|\]|\\|\||\-|\^|\$|\?|\*|\+|\{|\}|\(|\))','\\$1')" />
    </xsl:copy>
  </xsl:template>

  <xsl:template name="gloHits">
    <xsl:param name="self" />
    <xsl:param name="keyName" />
    <xsl:param name="needle" />
    <xsl:variable name="lang" select="dd:language($self)" />
    <xsl:variable name="blacklist">
      <!-- dd:urn:uuid:5dd5ca23-0273-4e9b-87df-1000a6e8e731?rel=implement -->
      <xsl:sequence select="$self/ancestor-or-self::dd:fragment/dd:item/dd:relations/dd:relation[contains(text(), 'glo-ignore')]" />
    </xsl:variable>
    <xsl:variable name="hits">
      <!-- NOTE: key does not accept a variable as name argument -->
      <xsl:choose>
        <xsl:when test="$keyName = 'abbr'">
          <xsl:apply-templates select="key('abbr', $needle, $root)" mode="hit">
            <xsl:with-param name="self" select="$self"/>
            <xsl:sort select="distance" data-type="number" order="descending" />
          </xsl:apply-templates>
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="key('term', $needle, $root)" mode="hit">
            <xsl:with-param name="self" select="$self"/>
            <xsl:sort select="distance" data-type="number" order="descending" />
          </xsl:apply-templates>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="maxDistance" select="$hits/dd:item[language = $lang and not(contains($blacklist, dd:name))]/distance[1]"/>
    <xsl:variable name="countMaxDistance" select="count($hits/dd:item[language = $lang and not(contains($blacklist, dd:name))]/distance[. = $maxDistance])"/>
    <xsl:for-each select="$hits/dd:item[not(dd:name = $self/dd:name)]">
      <glo>
        <xsl:attribute name="debug-value">
          <xsl:value-of select="$needle"/>
        </xsl:attribute>
        <xsl:attribute name="rel">
          <xsl:value-of select="concat('glo-', $keyName)"/>
        </xsl:attribute>
        <xsl:attribute name="count">
          <xsl:value-of select="count($hits/dd:item/dd:name)"/>
        </xsl:attribute>
        <xsl:attribute name="lang">
          <xsl:value-of select="count($hits/dd:item[language = $lang and not(contains($blacklist, dd:name))]/dd:name)"/>
        </xsl:attribute>
        <xsl:attribute name="distance">
          <xsl:value-of select="distance"/>
        </xsl:attribute>
        <xsl:attribute name="best">
          <xsl:value-of select="if (language = $lang and distance = $maxDistance and not(contains($blacklist, dd:name))) then $countMaxDistance else 0"/>
        </xsl:attribute>
        <xsl:value-of select="dd:name"/>
      </glo>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="dd:text//*[not(ancestor-or-self::xhtml:code)]/text() | dd:text/text()" mode="abbr">
    <xsl:param name="self" />
    <xsl:analyze-string select="." regex="{$abbrsRegex}" flags="i">
      <xsl:matching-substring>
          <xsl:call-template name="gloHits">
            <xsl:with-param name="self" select="$self"/>
            <xsl:with-param name="keyName" select="'abbr'"/>
            <xsl:with-param name="needle" select="regex-group(2)"/>
          </xsl:call-template>
          <xsl:call-template name="gloHits">
            <xsl:with-param name="self" select="$self"/>
            <xsl:with-param name="keyName" select="'term'"/>
            <xsl:with-param name="needle" select="lower-case(regex-group(2))"/>
          </xsl:call-template>
      </xsl:matching-substring>
    </xsl:analyze-string>
  </xsl:template>

  <xsl:template match="dd:relations">
    <xsl:variable name="self" select="parent::dd:item"/>
    <xsl:variable name="lookup">
      <xsl:if test="count($abbrs/*) > 0">
        <xsl:apply-templates select="$self/dd:text//*/text() | $self/dd:text/text()" mode="abbr">
          <xsl:with-param name="self" select="$self" />
        </xsl:apply-templates>
      </xsl:if>
    </xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
        <xsl:for-each-group select="$lookup/glo" group-by="concat(@rel, .)">
          <dd:relation ddsrc="prep1">
            <xsl:value-of select="concat('docdir:///', ., '/fragment?rel=', @rel, '&amp;count=', @count, '&amp;lang=', @lang,'&amp;distance=', @distance, '&amp;best=', @best)"/>
          </dd:relation>
        </xsl:for-each-group>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
