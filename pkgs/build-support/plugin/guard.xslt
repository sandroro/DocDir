<!--
  Checks the result of a plugin in transforms against its input, see doc/DD, chapter Plugins

  The stages of DocDir prove with an inverse transformation that they lose nothing, a plugin has none.
  Everything with a revision and all relations of the source have to be kept, otherwise the build stops.
  Items with changed or added content get an annotation, their revision still is the one of the source.
-->
<xsl:stylesheet version="2.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:dd="http://docdir.esg-gmbh.de"
  xmlns:dda="http://docdir.esg-gmbh.de/annotation"
  xmlns:log="http://docdir.esg-gmbh.de/annotation/log"
  xmlns:guard="http://docdir-plugin-guard"
  exclude-result-prefixes="xs guard">
  <xsl:output method="xml" indent="no" omit-xml-declaration="yes"/>

  <!-- file URL of the input of the plugin -->
  <xsl:param name="input" as="xs:string"/>
  <xsl:param name="plugin" as="xs:string"/>

  <xsl:key name="fragment" match="dd:fragment" use="dd:name"/>

  <xsl:variable name="in" select="doc($input)"/>
  <xsl:variable name="out" select="/"/>
  <xsl:variable name="inItems" select="$in//dd:item[@rev]"/>
  <xsl:variable name="outItems" select="$out//dd:item[@rev]"/>

  <!-- an element with a revision and its place in the document -->
  <xsl:function name="guard:revision" as="xs:string">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="string-join((local-name($e), $e/(dd:name|dda:name), $e/(dd:alias|dda:alias),
      concat('rev=', $e/@rev), concat('in ', $e/ancestor::*[@rev][1]/@rev)), ' ')"/>
  </xsl:function>
  <xsl:function name="guard:revisions" as="xs:string*">
    <xsl:param name="doc" as="document-node()"/>
    <xsl:sequence select="$doc//(dd:fragment|dd:item|dd:subfragments|dda:annotation)[@rev]/guard:revision(.)"/>
  </xsl:function>

  <!-- the destination of a relation or reference, parsed since prep2 -->
  <xsl:function name="guard:link" as="xs:string">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="string-join((local-name($e), string($e/@ddsrc),
      if ($e/raw) then ($e/raw, $e/url/string-join(.//text(), '|')) else string($e)), ' ')"/>
  </xsl:function>

  <!-- annotations of plugins which ran before -->
  <xsl:function name="guard:annotations" as="xs:string*">
    <xsl:param name="doc" as="document-node()"/>
    <xsl:sequence select="$doc//dda:annotation[dda:meta/log:facility = 'plugin']/concat('annotation ', dda:alias, ' of ', dda:name)"/>
  </xsl:function>

  <xsl:function name="guard:content" as="element()*">
    <xsl:param name="item" as="element()"/>
    <xsl:sequence select="$item/(dd:text|dd:object|dd:reference|dd:meta|dd:aliasScope|markdown)"/>
  </xsl:function>

  <xsl:template name="stop">
    <xsl:param name="reason" as="xs:string"/>
    <xsl:param name="details" as="xs:string*"/>
    <xsl:message terminate="yes">
      <xsl:value-of select="concat('docdir: the plugin ', $plugin, ' ', $reason, ':')"/>
      <xsl:for-each select="$details[position() &lt;= 10]">
        <xsl:value-of select="concat('&#10;  ', .)"/>
      </xsl:for-each>
      <xsl:if test="count($details) &gt; 10">
        <xsl:value-of select="concat('&#10;  and ', count($details) - 10, ' more')"/>
      </xsl:if>
    </xsl:message>
  </xsl:template>

  <!-- the items to annotate -->
  <xsl:variable name="changed" as="xs:string*" select="
    for $i in 1 to count($outItems)
    return if (deep-equal(guard:content($inItems[$i]), guard:content($outItems[$i]))) then ()
      else generate-id($outItems[$i])"/>
  <xsl:key name="changed" match="id" use="."/>
  <xsl:variable name="changedIds">
    <xsl:for-each select="$changed"><id><xsl:value-of select="."/></id></xsl:for-each>
  </xsl:variable>

  <xsl:template match="/">
    <xsl:variable name="inRevisions" select="guard:revisions($in)"/>
    <xsl:variable name="outRevisions" select="guard:revisions($out)"/>
    <xsl:if test="not(deep-equal($inRevisions, $outRevisions))">
      <xsl:variable name="removed" select="$inRevisions[not(. = $outRevisions)]"/>
      <xsl:variable name="added" select="$outRevisions[not(. = $inRevisions)]"/>
      <xsl:call-template name="stop">
        <xsl:with-param name="reason" select="'removed, moved or changed elements of the source, elements with rev have to be kept'"/>
        <xsl:with-param name="details" select="
          if (exists(($removed, $added))) then (for $r in $removed return concat('source: ', $r), for $a in $added return concat('plugin: ', $a))
          else 'the order or number differs'"/>
      </xsl:call-template>
    </xsl:if>

    <xsl:variable name="names" select="$out//dd:fragment[not(@rev)]/dd:name[count(key('fragment', ., $out)) &gt; 1]"/>
    <xsl:if test="exists($names)">
      <xsl:call-template name="stop">
        <xsl:with-param name="reason" select="'added fragments with a name which is used already'"/>
        <xsl:with-param name="details" select="$names/string(.)"/>
      </xsl:call-template>
    </xsl:if>

    <xsl:variable name="links" as="xs:string*">
      <xsl:for-each select="1 to count($inItems)">
        <xsl:variable name="i" select="."/>
        <xsl:variable name="item" select="$inItems[$i]"/>
        <xsl:variable name="before" select="$item/(dd:relations/dd:relation|dd:reference)/guard:link(.)"/>
        <xsl:variable name="links" select="$outItems[$i]/(dd:relations/dd:relation|dd:reference)"/>
        <xsl:variable name="after" select="$links/guard:link(.)"/>
        <!-- relations generated by the plugin are marked like those of prep1 -->
        <xsl:sequence select="
          for $l in $before[not(. = $after)] return concat('removed from ', $item/dd:name, ': ', $l),
          $links[not(@ddsrc = 'prep1')][not(guard:link(.) = $before)]/concat('added to ', $item/dd:name, ': ', guard:link(.))"/>
      </xsl:for-each>
    </xsl:variable>
    <xsl:if test="exists($links)">
      <xsl:call-template name="stop">
        <xsl:with-param name="reason" select="'changed relations or references of the source, only relations with ddsrc=&quot;prep1&quot; may be added'"/>
        <xsl:with-param name="details" select="$links"/>
      </xsl:call-template>
    </xsl:if>

    <xsl:variable name="annotations" select="guard:annotations($in)[not(. = guard:annotations($out))]"/>
    <xsl:if test="exists($annotations)">
      <xsl:call-template name="stop">
        <xsl:with-param name="reason" select="'removed annotations of other plugins'"/>
        <xsl:with-param name="details" select="$annotations"/>
      </xsl:call-template>
    </xsl:if>

    <xsl:variable name="added" select="count($out//dd:item[not(@rev)])"/>
    <xsl:if test="exists($changed) or $added &gt; 0">
      <xsl:message select="concat('docdir: warning: the plugin ', $plugin, ' changed the content of ', count($changed),
        ' and added ', $added, ' items, they are annotated with @plugin-', $plugin)"/>
    </xsl:if>
    <xsl:apply-templates/>
  </xsl:template>

  <!-- Identity transform -->
  <xsl:template match="@* | node()">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="dd:item[not(@rev) or key('changed', generate-id(), $changedIds)]">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()"/>
      <dda:annotation>
        <dda:alias><xsl:value-of select="concat('@plugin-', $plugin)"/></dda:alias>
        <dda:name><xsl:value-of select="dd:name"/></dda:name>
        <dda:reference>
          <xsl:value-of select="concat('docdir:///', dd:name, '/item', if (@rev) then concat('?rev=', @rev) else '')"/>
        </dda:reference>
        <dda:text>
          <xsl:value-of select="if (@rev)
            then concat('The plugin ', $plugin, ' changed this item, the revision is the one of the source.')
            else concat('The plugin ', $plugin, ' added this item, it is not part of the source.')"/>
        </dda:text>
        <dda:meta>
          <log:severity>warning</log:severity>
          <log:facility>plugin</log:facility>
        </dda:meta>
      </dda:annotation>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
