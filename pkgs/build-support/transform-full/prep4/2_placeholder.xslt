<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xhtml="http://www.w3.org/1999/xhtml"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:glo="http://docdir.esg-gmbh.de/glossary"
  xmlns:bib="http://docdir.esg-gmbh.de/bibliography"
  xmlns:saxon="http://saxon.sf.net/"
  exclude-result-prefixes="saxon"
  version="2.0">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes" />
  <xsl:include href="project.xslt"/>

  <xsl:variable name="root" select="/"/>
  <xsl:key name="urn" match="dd:fragment" use="dd:name"/>

  <!-- dd:urn:uuid:95240edf-771c-483e-82d5-85f5160cd8c8?rel=implement -->

  <xsl:key name="relations" match="dd:relation" use="key('urn', url/path[1])/ancestor-or-self::dd:fragment/dd:name"/>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" />
    </xsl:copy>
  </xsl:template>

  <xsl:template match="xhtml:*[@data-dd-placeholder='relation-rows']">
    <xsl:variable name="relSrc" select="@data-dd-relation-source" />
    <xsl:variable name="source" select="ancestor::dd:item[1]/dd:relations/dd:relation[url/query/rel = $relSrc]" />
    <xsl:variable name="relDst" select="@data-dd-relation-destination" />
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="key('urn', $source/url/path[1])" mode="relation-rows">
        <xsl:with-param name="dest" select="ancestor::dd:item[1]/dd:relations/dd:relation[url/query/rel = $relDst]/url/path[1]" />
        <xsl:with-param name="type" select="@data-dd-relation-type" />
        <xsl:with-param name="dir" select="@data-dd-relation-direction" />
      </xsl:apply-templates>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment" mode="relation-rows">
    <xsl:param name="dest" />
    <xsl:param name="type" />
    <xsl:param name="dir" />
    <xsl:for-each-group select="key('relations', $dest, .)[url/query/rel = $type]" group-by="parent::dd:relations/parent::dd:item/dd:name">
      <xhtml:tr data-dd-gen="prep4">
        <xhtml:td>
          <xhtml:a href="{parent::dd:relations/parent::dd:item/identifier}" data-dd-auto-label="true" />
        </xhtml:td>
        <xhtml:td>
          <xsl:choose>
            <xsl:when test="$dir = 'bidirect'">
              <xsl:call-template name="relation-rows-cell">
                <xsl:with-param name="destset" select="current-group()"/>
              </xsl:call-template>
            </xsl:when>
            <xsl:when test="$dir = 'inverse'">
              <xsl:call-template name="relation-rows-cell">
                <xsl:with-param name="destset" select="current-group()[url/query/dir = 'inverse']"/>
              </xsl:call-template>
            </xsl:when>
            <xsl:otherwise>
              <xsl:call-template name="relation-rows-cell">
                <xsl:with-param name="destset" select="current-group()[not(url/query/dir)]"/>
              </xsl:call-template>
            </xsl:otherwise>
          </xsl:choose>
        </xhtml:td>
      </xhtml:tr>
    </xsl:for-each-group>
  </xsl:template>

  <xsl:template name="relation-rows-cell">
    <xsl:param name="destset"/>
      <xsl:for-each select="$destset">
        <xsl:if test="position() > 1">
          <xsl:text>, </xsl:text>
        </xsl:if>
        <xhtml:a href="{raw}" data-dd-auto-label="true" />
      </xsl:for-each>
  </xsl:template>

  <xsl:template match="xhtml:*[@data-dd-placeholder='relation-tree']">
    <xsl:variable name="relSrc" select="@data-dd-relation-root" />
    <xsl:variable name="source" select="ancestor::dd:item[1]/dd:relations/dd:relation[url/query/rel = $relSrc]" />
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="key('urn', $source/url/path[1])" mode="relation-tree">
        <xsl:with-param name="type" select="@data-dd-relation-type" />
        <xsl:with-param name="cols" select="@data-dd-relation-columns" />
        <xsl:with-param name="lvl" select="''" />
      </xsl:apply-templates>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:fragment" mode="relation-tree">
    <xsl:param name="type" />
    <xsl:param name="cols" />
    <xsl:param name="lvl" />
    <xsl:variable name="self" select="dd:item" />
    <xhtml:tr data-dd-gen="prep4">
      <xhtml:td>
        <xsl:apply-templates select="$self" mode="relation-tree">
          <xsl:with-param name="lvl" select="$lvl" />
        </xsl:apply-templates>
      </xhtml:td>
      <xsl:for-each select="tokenize($cols, ' ')">
        <xsl:variable name="col" select="." />
        <xhtml:td>
            <xsl:apply-templates select="key('urn', $self/dd:relations/dd:relation/url[query/rel = $col and not(query/dir)]/path[1], $root)/dd:item" mode="relation-tree">
              <xsl:with-param name="lvl" select="'•&#8199;'" />
            </xsl:apply-templates>
        </xhtml:td>
      </xsl:for-each>
    </xhtml:tr>
    <xsl:apply-templates select="key('urn', dd:item/dd:relations/dd:relation/url[query/rel = $type and not(query/dir)]/path[1])" mode="relation-tree">
      <xsl:with-param name="type" select="$type" />
      <xsl:with-param name="cols" select="$cols" />
      <xsl:with-param name="lvl" select="concat($lvl, '•&#8199;')" />
    </xsl:apply-templates>
  </xsl:template>

  <xsl:template match="dd:item" mode="relation-tree">
    <xsl:param name="lvl" />
    <xhtml:span>
      <xsl:value-of select="$lvl" />
    </xhtml:span>
    <xhtml:a href="{identifier}" data-dd-auto-label="true" />
    <xhtml:br/>
    <xsl:apply-templates select="dd:meta/dd:link" mode="relation-tree">
      <xsl:with-param name="lvl" select="$lvl" />
    </xsl:apply-templates>
  </xsl:template>

  <xsl:template match="dd:link" mode="relation-tree">
    <xsl:param name="lvl" />
    <xhtml:span class="text-muted">
      <xsl:value-of select="$lvl" />
    </xhtml:span>
    <xhtml:span>
      <xsl:value-of select="'◦&#8199;'" />
    </xhtml:span>
    <xhtml:a href="{dd:href}">
      <xsl:value-of select="dd:label" />
    </xhtml:a>
    <xhtml:br/>
  </xsl:template>

  <!-- dd:urn:uuid:9ee5feff-d175-4c69-842f-2a1567e969f5?rel=implement -->

  <xsl:key name="def" match="dd:item/dd:meta[glo:abbr|glo:term]" use="../dd:name"/>

  <xsl:template match="xhtml:*[@data-dd-placeholder='definitions']">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xhtml:dl>
        <xsl:variable name="def-list">
          <xsl:apply-templates select="./ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//dd:relation[url/query/rel = ('glo-abbr', 'glo-term') and url/query/best > 0]" mode="add"/>
        </xsl:variable>
        <xsl:for-each-group select="$def-list/entry" group-by="xhtml:dt/text()">
          <xsl:sort select="current-grouping-key()" />
          <xsl:copy-of select="node()" />
        </xsl:for-each-group>
      </xhtml:dl>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation" mode="add">
    <xsl:variable name="hit" select="key('def',url/path[1],$root)" />
    <xsl:if test="$hit[1]">
      <entry>
        <xhtml:dt>
          <xsl:value-of select="$hit[1]/glo:term"/>
          <xsl:if test="$hit[1]/glo:abbr">
            <xsl:text> (</xsl:text>
            <xsl:value-of select="$hit[1]/glo:abbr"/>
            <xsl:text>)</xsl:text>
          </xsl:if>
        </xhtml:dt>
        <xhtml:dd>
          <xsl:value-of select="$hit[1]/glo:desc"/>
        </xhtml:dd>
      </entry>
    </xsl:if>
  </xsl:template>

  <!-- dd:urn:uuid:b104eae1-1a6c-490d-9c41-474ccf80509e?rel=implement -->

  <xsl:template match="xhtml:*[@data-dd-placeholder='abbreviation-rows']">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
        <xsl:variable name="abbr-list">
          <xsl:apply-templates select="./ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//dd:relation[url/query/rel = 'glo-abbr' and url/query/best > 0]" mode="add_abbr"/>
        </xsl:variable>
        <xsl:for-each-group select="$abbr-list/xhtml:tr" group-by="concat(xhtml:td[1], xhtml:td[2])">
          <xsl:sort select="current-grouping-key()"/>
          <xsl:copy-of select="." />
        </xsl:for-each-group>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation" mode="add_abbr">
    <xsl:variable name="hit" select="key('def',url/path[1],$root)"/>
    <xsl:if test="$hit[1]">
      <xhtml:tr>
        <xhtml:td>
          <xsl:value-of select="$hit[1]/glo:abbr"/>
        </xhtml:td>
        <xhtml:td>
          <xsl:value-of select="$hit[1]/glo:term"/>
        </xhtml:td>
      </xhtml:tr>
    </xsl:if>
  </xsl:template>

  <!-- dd:urn:uuid:493ef0ab-0145-446f-9b0f-bdb51f7c8afa?rel=implement -->

  <xsl:template match="xhtml:*[@data-dd-placeholder='glossary']">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xhtml:dl>
        <xsl:variable name="def-list">
          <xsl:apply-templates select="./ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]//dd:relation[url/query/rel = ('glo-abbr', 'glo-term') and url/query/best > 0]" mode="add_glo"/>
        </xsl:variable>
        <xsl:for-each-group select="$def-list/entry" group-by="xhtml:dt/text()">
          <xsl:sort select="current-grouping-key()" />
          <xsl:copy-of select="node()" />
        </xsl:for-each-group>
      </xhtml:dl>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:relation" mode="add_glo">
    <xsl:variable name="hit" select="key('def',url/path[1],$root)" />
    <xsl:if test="$hit[1]/glo:desc">
      <entry>
        <xhtml:dt>
          <xsl:value-of select="$hit[1]/glo:term"/>
          <xsl:if test="$hit[1]/glo:abbr">
            <xsl:text> (</xsl:text>
            <xsl:value-of select="$hit[1]/glo:abbr"/>
            <xsl:text>)</xsl:text>
          </xsl:if>
        </xhtml:dt>
        <xhtml:dd>
          <xsl:value-of select="$hit[1]/glo:desc"/>
        </xhtml:dd>
      </entry>
    </xsl:if>
  </xsl:template>

  <!-- dd:urn:uuid:3ae3dc50-938b-4bd4-9c3f-c8b333d86bcd?rel=implement -->

  <xsl:key
    name="referenced-frags"
    match="dd:relation[
      not(url/query/dir='inverse')
      and ((@ddsrc='text' and @ddlnklabel='') or url/query/rel='apply')
      and not(contains(string-join(key('urn',url/path[1],$root)/ancestor-or-self::dd:fragment[dd:item/dd:text/xhtml:article][1]/dd:item/dd:name/text(), ' '),
          ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]/dd:item/dd:name/text()))]"
    use="ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]"/>

  <xsl:template match="dd:item" mode="article">
    <xsl:copy-of select="ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1]/dd:item" />
  </xsl:template>

  <xsl:template match="dd:relation" mode="entry">
    <xsl:param name="self" />
    <xsl:variable name="scopedHit">
      <xsl:apply-templates select="key('urn',url/path[1],$root)/dd:item" mode="article">
        <xsl:sort select="count(./ancestor::dd:fragment intersect $self/ancestor::dd:fragment)" data-type="number" order="descending" />
      </xsl:apply-templates>
    </xsl:variable>
    <entry>
      <xsl:attribute name="kind">
        <xsl:value-of select="url/query/rel/text()" />
      </xsl:attribute>
      <xsl:copy-of select="$scopedHit/dd:item[1]" />
    </entry>
  </xsl:template>

  <xsl:template match="dd:item" mode="dl">
    <xhtml:dt>
      <xsl:text>[</xsl:text>
      <xsl:value-of select="dd:alias" />
      <xsl:text>]</xsl:text>
    </xhtml:dt>
    <xhtml:dd>
      <xsl:if test="dd:meta/bib:note">
        <xsl:value-of select="dd:meta/bib:note" />
        <xsl:text>; </xsl:text>
      </xsl:if>
      <xsl:if test="dd:meta/bib:author">
        <xsl:value-of select="dd:meta/bib:author" />
        <xsl:text>: </xsl:text>
      </xsl:if>
      <xhtml:i>
        <xsl:value-of select="dd:text/xhtml:article/xhtml:h1" />
        <xsl:text>. </xsl:text>
      </xhtml:i>
      <xsl:if test="dd:meta/bib:publisher">
        <xsl:value-of select="dd:meta/bib:publisher" />
        <xsl:text>, </xsl:text>
      </xsl:if>
      <xsl:if test="dd:meta/bib:organization">
        <xsl:value-of select="dd:meta/bib:organization" />
        <xsl:text>, </xsl:text>
      </xsl:if>
      <xsl:if test="dd:meta/bib:address">
        <xsl:value-of select="dd:meta/bib:address" />
        <xsl:text>, </xsl:text>
      </xsl:if>
      <xsl:if test="dd:meta/bib:date">
        <xsl:value-of select="dd:meta/bib:date" />
      </xsl:if>
    </xhtml:dd>
  </xsl:template>

  <xsl:template match="xhtml:*[@data-dd-placeholder='referenced-docs' or @data-dd-placeholder='applicable-docs']">
    <xsl:variable name="self" select="." />
    <xsl:variable name="self-pl" select="@data-dd-placeholder" />
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:variable name="referenced-articles">
          <xsl:apply-templates select="key('referenced-frags', ancestor::dd:fragment[dd:item/dd:text/xhtml:article][1])" mode="entry">
            <xsl:with-param name="self" select="." />
          </xsl:apply-templates>
      </xsl:variable>
      <xhtml:dl>
        <xsl:attribute name="class">bibliography</xsl:attribute>
        <xsl:for-each-group select="$referenced-articles/entry" group-by="dd:item/dd:name">
          <xsl:sort select="current-group()[1]/dd:item/dd:alias" />
          <xsl:if test="($self-pl='applicable-docs' and count(current-group()[@kind='apply']) > 0)
                        or ($self-pl='referenced-docs' and count(current-group()[@kind='apply']) = 0)">
            <xsl:apply-templates select="current-group()[1]/dd:item" mode="dl" />
          </xsl:if>
        </xsl:for-each-group>
      </xhtml:dl>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
