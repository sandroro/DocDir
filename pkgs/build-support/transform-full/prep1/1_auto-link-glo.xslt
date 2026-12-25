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

  <!--
    Finding abbreviations and terms in text.

    Semantics (unchanged): a glossary string (glo:abbr or glo:term) matches like a regex with the
    flag "i" at the start of a text node or after a boundary character [^\w_\-], optionally followed by
    "s", and has to be followed by a boundary character or the end of the text node. Matches are
    found from left to right, the longest glossary string wins. A boundary character after a match
    belongs to that match, so it cannot start the next one.

    Instead of one regular expression with every glossary string as an alternative (cost grows
    with the number of glossary entries for every character of text), candidates are looked up by
    the token they start with (key gloHead), so the cost depends on the amount of text only.
  -->
  <xsl:variable name="gloAny" select="exists(//glo:abbr[string(.)] | //glo:term[string(.)])" />
  <xsl:key name="gloHead" match="glo:abbr[string(.)] | glo:term[string(.)]" use="dd:gloFold(replace(., '^([\w_\-]*)[^\w_\-].*$', '$1', 's'))"/>

  <!-- pre-selection only (key gloHead), candidates are confirmed with the regex flag "i" (dd:gloRegex);
       has to be equal for all strings the flag "i" treats as equal: lower-case() alone turns U+0130 into two
       characters and keeps variants such as the long s (U+017F) or the final sigma (U+03C2) apart -->
  <xsl:function name="dd:gloFold" as="xs:string">
    <xsl:param name="s" as="xs:string" />
    <xsl:sequence select="translate(lower-case(upper-case(lower-case(translate($s, '&#x130;', 'i')))), '&#x3C2;', '&#x3C3;')" />
  </xsl:function>

  <!-- glossary string escaped for regex use -->
  <!-- see also http://www.xqueryfunctions.com/xq/functx_escape-for-regex.html -->
  <xsl:function name="dd:gloRegex" as="xs:string">
    <xsl:param name="g" as="xs:string" />
    <xsl:sequence select="replace($g,'(\.|\[|\]|\\|\||\-|\^|\$|\?|\*|\+|\{|\}|\(|\))','\\$1')" />
  </xsl:function>

  <!-- the glossary strings found in $text, in document order -->
  <xsl:function name="dd:gloScan" as="xs:string*">
    <xsl:param name="text" as="xs:string" />
    <!-- 'b' for each boundary character, 'w' for any other -->
    <xsl:variable name="mask" select="replace(replace($text, '[\w_\-]', 'w'), '[^w]', 'b')" />
    <xsl:variable name="tokens" select="tokenize($text, '[^\w_\-]')" />
    <xsl:variable name="starts" select="(1, for $b in index-of(string-to-codepoints($mask), 98) return $b + 1)" />
    <xsl:variable name="candidates" as="element()*">
      <xsl:for-each select="1 to count($tokens)">
        <xsl:variable name="i" select="." />
        <xsl:variable name="token" select="dd:gloFold($tokens[$i])" />
        <xsl:variable name="glos" select="key('gloHead', ($token, if (ends-with($token, 's')) then substring($token, 1, string-length($token) - 1) else ()), $root)" />
        <xsl:if test="$glos">
          <xsl:variable name="t" select="$starts[$i]" />
          <!-- (length, last consumed position) of the first matching length, longest first -->
          <xsl:variable name="hits" as="xs:integer*">
            <xsl:for-each select="distinct-values(for $g in $glos return string-length($g))">
              <xsl:sort select="." data-type="number" order="descending" />
              <xsl:variable name="l" select="." />
              <xsl:variable name="n" select="$t + $l" />
              <xsl:if test="some $g in $glos[string-length(.) = $l] satisfies matches(substring($text, $t, $l), concat('^(', dd:gloRegex($g), ')$'), 'i')">
                <xsl:choose>
                  <xsl:when test="substring($text, $n, 1) = ('s', 'S', '&#x17F;') and substring($mask, $n + 1, 1) = ('b', '')">
                    <xsl:sequence select="$l, if (substring($mask, $n + 1, 1) = 'b') then $n + 1 else $n" />
                  </xsl:when>
                  <xsl:when test="substring($mask, $n, 1) = ('b', '')">
                    <xsl:sequence select="$l, if (substring($mask, $n, 1) = 'b') then $n else $n - 1" />
                  </xsl:when>
                </xsl:choose>
              </xsl:if>
            </xsl:for-each>
          </xsl:variable>
          <xsl:if test="exists($hits)">
            <!-- b: position of the leading boundary character, 0 for the start of the text -->
            <candidate b="{if ($i = 1) then 0 else $t - 1}" t="{$t}" l="{$hits[1]}" e="{$hits[2]}" />
          </xsl:if>
        </xsl:if>
      </xsl:for-each>
    </xsl:variable>
    <!-- left to right: a candidate whose leading boundary was consumed by the previous match is skipped;
         no recursion, a text can contain thousands of matches -->
    <xsl:iterate select="$candidates">
      <xsl:param name="last" select="-1" as="xs:integer" />
      <xsl:variable name="hit" select="xs:integer(@b) gt $last" />
      <xsl:if test="$hit">
        <xsl:sequence select="substring($text, xs:integer(@t), xs:integer(@l))" />
      </xsl:if>
      <xsl:next-iteration>
        <xsl:with-param name="last" select="if ($hit) then xs:integer(@e) else $last" />
      </xsl:next-iteration>
    </xsl:iterate>
  </xsl:function>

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
    <xsl:for-each select="dd:gloScan(.)">
          <xsl:call-template name="gloHits">
            <xsl:with-param name="self" select="$self"/>
            <xsl:with-param name="keyName" select="'abbr'"/>
            <xsl:with-param name="needle" select="."/>
          </xsl:call-template>
          <xsl:call-template name="gloHits">
            <xsl:with-param name="self" select="$self"/>
            <xsl:with-param name="keyName" select="'term'"/>
            <xsl:with-param name="needle" select="lower-case(.)"/>
          </xsl:call-template>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="dd:relations">
    <xsl:variable name="self" select="parent::dd:item"/>
    <xsl:variable name="lookup">
      <xsl:if test="$gloAny">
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
