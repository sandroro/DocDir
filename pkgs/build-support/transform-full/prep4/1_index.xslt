<xsl:stylesheet
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  exclude-result-prefixes="xs"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:saxon="http://saxon.sf.net/"
  xmlns:dd="http://docdir.esg-gmbh.de"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" saxon:next-in-chain="./2_placeholder.xslt" />
  <!-- dd:urn:uuid:05f412df-b117-4e1c-a3e3-7dec68c52945?rel=implement  -->

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <!-- Articles without nested articles: evaluated once per article instead of once per candidate node. -->
  <xsl:key name="leafArticle" match="dd:fragment[dd:item/dd:text/xhtml:article and not(boolean(dd:subfragments/descendant::xhtml:article))]" use="generate-id()"/>

  <!-- Sibling counts, computed once in document order instead of preceding-sibling per node:
       f = count(preceding-sibling::dd:fragment),
       s = count(preceding-sibling::dd:fragment[dd:item/dd:text/xhtml:section[not(@class) or not(contains(@class, 'prelim'))]]) -->
  <xsl:variable name="sibIdx">
    <xsl:for-each select="//*[dd:fragment]">
      <xsl:for-each select="dd:fragment">
        <f id="{generate-id()}" n="{position() - 1}"/>
      </xsl:for-each>
      <xsl:variable name="off" select="if (dd:fragment[1][dd:item/dd:text/xhtml:section[not(@class) or not(contains(@class, 'prelim'))]]) then 0 else 1"/>
      <xsl:for-each-group select="dd:fragment" group-starting-with="dd:fragment[dd:item/dd:text/xhtml:section[not(@class) or not(contains(@class, 'prelim'))]]">
        <xsl:variable name="k" select="position() - $off"/>
        <xsl:for-each select="current-group()">
          <s id="{generate-id()}" n="{if (dd:item/dd:text/xhtml:section[not(@class) or not(contains(@class, 'prelim'))]) then $k - 1 else $k}"/>
        </xsl:for-each>
      </xsl:for-each-group>
    </xsl:for-each>
  </xsl:variable>
  <xsl:key name="fBefore" match="f" use="@id"/>
  <xsl:key name="sBefore" match="s" use="@id"/>
  <xsl:function name="dd:fBefore" as="xs:integer">
    <xsl:param name="frag" as="element()?"/>
    <xsl:sequence select="if ($frag) then xs:integer(key('fBefore', generate-id($frag), $sibIdx)/@n) else 0"/>
  </xsl:function>
  <xsl:function name="dd:sBefore" as="xs:integer">
    <xsl:param name="frag" as="element()?"/>
    <xsl:sequence select="if ($frag) then xs:integer(key('sBefore', generate-id($frag), $sibIdx)/@n) else 0"/>
  </xsl:function>

  <xsl:template name="fragment">
    <xsl:for-each select="parent::dd:*/parent::dd:item/parent::dd:fragment/ancestor::dd:fragment[not(boolean(dd:item/dd:text/xhtml:article))]">
      <xsl:value-of select="dd:fBefore(.) + 1" />
      <xsl:text>.</xsl:text>
    </xsl:for-each>
    <xsl:value-of select="dd:fBefore(parent::dd:*/parent::dd:item/parent::dd:fragment) + 1" />
  </xsl:template>

  <xsl:template name="section">
    <xsl:for-each select="parent::dd:*/parent::dd:item/parent::dd:fragment/ancestor::dd:fragment[not(boolean(dd:item/dd:text/xhtml:article))]">
      <xsl:value-of select="dd:sBefore(.) + count(dd:item/dd:text/xhtml:section[not(@class) or not(contains(@class, 'prelim'))][1])" />
      <xsl:text>.</xsl:text>
    </xsl:for-each>
    <xsl:value-of select="dd:sBefore(parent::dd:*/parent::dd:item/parent::dd:fragment) + count(parent::dd:*/xhtml:section[not(@class) or not(contains(@class, 'prelim'))][1])" />
  </xsl:template>

  <xsl:template name="section-level">
    <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:section and not(boolean(ancestor::dd:fragment[not(boolean(dd:item/dd:text/xhtml:section) or boolean(dd:item/dd:text/xhtml:article))]))]) + 1"/>
  </xsl:template>

  <xsl:template name="table-sub-level">
    <xsl:value-of select="count(ancestor::dd:fragment[boolean(ancestor::dd:fragment[boolean(dd:item/dd:text/xhtml:table[boolean(xhtml:caption)])])])"/>
  </xsl:template>

  <xsl:template name="figure-sub-level">
    <xsl:value-of select="count(ancestor::dd:fragment[boolean(ancestor::dd:fragment[boolean(dd:item/dd:*/xhtml:figure)])])"/>
  </xsl:template>

  <xsl:template name="prelim-sub-level">
    <xsl:value-of select="count(ancestor::dd:fragment[boolean(ancestor::dd:fragment[boolean(dd:item/dd:text/xhtml:section[contains(@class, 'prelim')])])])"/>
  </xsl:template>

  <xsl:template name="docdir-index">
    <xsl:param name="type" />
    <xsl:param name="prefix" />
    <xsl:param name="suffix" />
    <xsl:attribute name="data-dd-idx">
      <xsl:value-of select="$prefix"/>
      <xsl:if test="$suffix != ''">
        <xsl:text>-</xsl:text>
        <xsl:value-of select="$suffix"/>
      </xsl:if>
    </xsl:attribute>
    <xsl:attribute name="data-dd-idx-type">
      <xsl:value-of select="$type"/>
    </xsl:attribute>
  </xsl:template>

  <xsl:template match="dd:fragment[key('leafArticle', generate-id())]/dd:subfragments//dd:*[contains('text object', local-name())]/xhtml:*[1]">
    <xsl:variable name="frag"><xsl:call-template name="fragment" /></xsl:variable>
    <xsl:variable name="figSubLvl"><xsl:call-template name="figure-sub-level" /></xsl:variable>
    <xsl:variable name="tblSubLvl"><xsl:call-template name="table-sub-level" /></xsl:variable>
    <xsl:variable name="prelimSubLvl"><xsl:call-template name="prelim-sub-level" /></xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="data-dd-fragment-idx">
        <xsl:copy-of select="$frag"/>
      </xsl:attribute>
      <xsl:choose>
        <xsl:when test="local-name() = 'figure' or (contains(' img object ', concat(' ', local-name(), ' ')) and $figSubLvl &gt; 0)">
          <xsl:variable name="fig">
            <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//xhtml:figure[. &lt;&lt; current() or . is current()])"/>
          </xsl:variable>
          <xsl:variable name="figSuf"><xsl:value-of select="string-join(tokenize($frag, '\.')[position() &gt; (last() - $figSubLvl)], '.')" /></xsl:variable>
          <xsl:attribute name="data-dd-figure-idx">
            <xsl:copy-of select="$fig"/>
          </xsl:attribute>
          <xsl:attribute name="data-dd-figure-sub-lvl">
            <xsl:copy-of select="$figSubLvl"/>
          </xsl:attribute>
          <xsl:call-template name="docdir-index">
            <xsl:with-param name="type" select="'F'" />
            <xsl:with-param name="prefix" select="$fig" />
            <xsl:with-param name="suffix" select="$figSuf" />
          </xsl:call-template>
        </xsl:when>
        <xsl:when test="(local-name() = 'table' and boolean(xhtml:caption)) or (contains(' thead tbody tfoot tr th td ', concat(' ', local-name(), ' ')) and $tblSubLvl &gt; 0)">
          <xsl:variable name="tbl">
            <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//xhtml:table[xhtml:caption and (. &lt;&lt; current() or . is current())])"/>
          </xsl:variable>
          <xsl:variable name="tblSuf"><xsl:value-of select="string-join(tokenize($frag, '\.')[position() &gt; (last() - $tblSubLvl)], '.')" /></xsl:variable>
          <xsl:attribute name="data-dd-table-idx">
            <xsl:copy-of select="$tbl"/>
          </xsl:attribute>
          <xsl:attribute name="data-dd-table-sub-lvl">
            <xsl:copy-of select="$tblSubLvl"/>
          </xsl:attribute>
          <xsl:call-template name="docdir-index">
            <xsl:with-param name="type" select="'T'" />
            <xsl:with-param name="prefix" select="$tbl" />
            <xsl:with-param name="suffix" select="$tblSuf" />
          </xsl:call-template>
        </xsl:when>
        <xsl:when test="(local-name() = 'section' and contains(@class, 'prelim')) or $prelimSubLvl &gt; 0">
          <xsl:variable name="prelim">
            <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//xhtml:section[contains(@class, 'prelim') and (. &lt;&lt; current() or . is current())])"/>
          </xsl:variable>
          <xsl:variable name="prelimSuf"><xsl:value-of select="string-join(tokenize($frag, '\.')[position() &gt; (last() - $prelimSubLvl)], '.')" /></xsl:variable>
          <xsl:attribute name="data-dd-prelim-idx">
            <xsl:copy-of select="$prelim"/>
          </xsl:attribute>
          <xsl:attribute name="data-dd-prelim-sub-lvl">
            <xsl:copy-of select="$prelimSubLvl"/>
          </xsl:attribute>
          <xsl:call-template name="docdir-index">
            <xsl:with-param name="type" select="'P'" />
            <xsl:with-param name="prefix" select="$prelim" />
            <xsl:with-param name="suffix" select="$prelimSuf" />
          </xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
          <xsl:variable name="sec"><xsl:call-template name="section" /></xsl:variable>
          <xsl:variable name="secLvl"><xsl:call-template name="section-level" /></xsl:variable>
          <xsl:variable name="secPre"><xsl:value-of select="string-join(tokenize($sec, '\.')[position() &lt;= $secLvl], '.')" /></xsl:variable>
          <xsl:variable name="secSuf"><xsl:value-of select="string-join(tokenize($frag, '\.')[position() &gt;= $secLvl], '.')" /></xsl:variable>
          <xsl:attribute name="data-dd-section-idx">
            <xsl:copy-of select="$sec"/>
          </xsl:attribute>
          <xsl:attribute name="data-dd-section-lvl">
            <xsl:copy-of select="$secLvl"/>
          </xsl:attribute>
          <xsl:call-template name="docdir-index">
            <xsl:with-param name="type" select="'S'" />
            <xsl:with-param name="prefix" select="$secPre" />
            <xsl:with-param name="suffix" select="$secSuf" />
          </xsl:call-template>
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment[dd:item/dd:text/xhtml:article]/dd:subfragments//dd:reference">
    <xsl:variable name="frag"><xsl:call-template name="fragment" /></xsl:variable>
    <xsl:variable name="ref">
      <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//dd:reference[. &lt;&lt; current() or . is current()])"/>
    </xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="data-dd-fragment-idx">
        <xsl:copy-of select="$frag"/>
      </xsl:attribute>
      <xsl:attribute name="data-dd-reference-idx">
        <xsl:copy-of select="$ref"/>
      </xsl:attribute>
      <xsl:call-template name="docdir-index">
        <xsl:with-param name="type" select="'R'" />
        <xsl:with-param name="prefix" select="$ref" />
        <xsl:with-param name="suffix" select="''" />
      </xsl:call-template>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment[dd:item/dd:text/xhtml:article]/dd:subfragments//dd:*/xhtml:*//xhtml:figure">
    <xsl:variable name="fig">
      <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//xhtml:figure[. &lt;&lt; current() or . is current()])"/>
    </xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="data-dd-figure-idx">
        <xsl:copy-of select="$fig"/>
      </xsl:attribute>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment[dd:item/dd:text/xhtml:article]/dd:subfragments//dd:text/xhtml:*//xhtml:table">
    <xsl:variable name="tbl">
      <xsl:value-of select="count(ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//xhtml:table[xhtml:caption and (. &lt;&lt; current() or . is current())])"/>
    </xsl:variable>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:attribute name="data-dd-table-idx">
        <xsl:copy-of select="$tbl"/>
      </xsl:attribute>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
