// Converts the fragment.full.xml of the stage prep4 to generated/document.json for the website
//
// The input is described by the schema in DOCDIR_SCHEMA, see chapter Plugins of the documentation of DocDir.
// Each article becomes a page, its subfragments are part of its HTML.
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { DOMParser } from '@xmldom/xmldom'

const DD = 'http://docdir.esg-gmbh.de'
const XHTML = 'http://www.w3.org/1999/xhtml'
const here = dirname(fileURLToPath(import.meta.url))

const elements = node => Array.from(node?.childNodes ?? []).filter(n => n.nodeType === 1)
const child = (node, name) => elements(node).find(n => n.namespaceURI === DD && n.localName === name)
const textOf = (node, name) => child(node, name)?.textContent ?? ''
const all = (node, name) => Array.from(node.getElementsByTagNameNS(XHTML, name))
const subfragments = fragment => elements(child(fragment, 'subfragments')).filter(n => n.localName === 'fragment')

const urnOf = fragment => textOf(fragment, 'name')
const contentOf = fragment => {
  const item = child(fragment, 'item')
  return child(item, 'text') ?? child(item, 'object') ?? child(item, 'reference')
}
const isArticle = fragment => elements(contentOf(fragment)).some(n => n.localName === 'article')

// XML may use any prefix (xhtml:img) and empty elements (<td/>), HTML knows neither
const voidElements = new Set(['area', 'br', 'col', 'hr', 'img', 'input', 'source', 'wbr'])
const escape = text => text.replace(/[&<>"]/g, c => `&#${c.charCodeAt(0)};`)
const toHtml = node => {
  if (node.nodeType === 3 || node.nodeType === 4) return escape(node.data)
  if (node.nodeType !== 1) return ''
  const name = node.localName
  const attributes = Array.from(node.attributes)
    .filter(a => !a.name.startsWith('xmlns')).map(a => ` ${a.name}="${escape(a.value)}"`).join('')
  if (voidElements.has(name)) return `<${name}${attributes}>`
  return `<${name}${attributes}>${Array.from(node.childNodes).map(toHtml).join('')}</${name}>`
}

// docdir:///urn:…/item?rev=… -> #/urn:…
const linkTo = url => `#/${url.replace(/^docdir:\/\/\//, '').split(/[/?]/)[0]}`

export function convertDocument (xml) {
  const doc = new DOMParser().parseFromString(xml, 'text/xml')
  const pages = []

  const element = (name, text, attributes = {}) => {
    const e = doc.createElementNS(XHTML, name)
    for (const [key, value] of Object.entries(attributes)) e.setAttribute(key, value)
    e.appendChild(doc.createTextNode(text))
    return e
  }

  // the XHTML elements of a fragment with those of its subfragments
  const render = (fragment, level, page) => {
    const content = contentOf(fragment)
    const urn = urnOf(fragment)
    if (content.localName === 'reference') {
      const dest = elements(content).find(n => n.localName === 'dest')
      const part = name => elements(dest).find(n => n.localName === name)?.textContent
      const raw = elements(content).find(n => n.localName === 'raw').textContent
      const p = element('p', 'Reference: ', { id: urn })
      p.appendChild(part('available') === 'true'
        ? element('a', part('label'), { href: linkTo(raw) })
        : element('span', 'not available'))
      return [p]
    }

    const nodes = elements(content)
    const first = nodes[0]
    if (!first) return []
    first.setAttribute('id', urn)
    const index = first.getAttribute('data-dd-idx')
    if (first.localName === 'section') {
      const heading = all(first, 'h1')[0]
      const title = heading?.textContent ?? textOf(child(fragment, 'item'), 'alias')
      page.sections.push({ urn, level, title: `${index ?? ''} ${title}`.trim() })
      if (heading && index) heading.insertBefore(doc.createTextNode(`${index} `), heading.firstChild)
    }
    for (const node of nodes) {
      const headings = [1, 2, 3, 4, 5, 6].flatMap(n => all(node, `h${n}`).map(h => [n, h]))
      for (const [n, h] of headings) {
        const renamed = element(`h${Math.min(6, n + level)}`, '')
        while (h.firstChild) renamed.appendChild(h.firstChild)
        h.parentNode.replaceChild(renamed, h)
      }
      for (const a of all(node, 'a')) {
        const href = a.getAttribute('href') ?? ''
        if (href.startsWith('docdir:')) a.setAttribute('href', linkTo(href))
      }
      for (const [name, label] of [['table', 'Table'], ['figure', 'Figure']]) {
        const captioned = [...(node.localName === name ? [node] : []), ...all(node, name)]
        for (const e of captioned) {
          const caption = elements(e).find(n => n.localName === 'caption' || n.localName === 'figcaption')
          const number = e.getAttribute(`data-dd-${name}-idx`)
          if (caption && number) caption.insertBefore(element('strong', `${label} ${number}: `), caption.firstChild)
        }
      }
      const placeholders = [node, ...Array.from(node.getElementsByTagName('*'))]
        .filter(n => n.getAttribute('data-dd-placeholder') === 'subfragments')
      for (const placeholder of placeholders) {
        const subs = subfragments(fragment).filter(f => !isArticle(f)).flatMap(f => render(f, level + 1, page))
        for (const e of subs) placeholder.appendChild(e)
        placeholder.removeAttribute('data-dd-placeholder')
      }
    }
    return nodes
  }

  // articles may be nested in fragments of other articles
  const addPages = (fragment, parent) => {
    let page = parent
    if (isArticle(fragment)) {
      const item = child(fragment, 'item')
      page = { urn: urnOf(fragment), alias: textOf(item, 'alias'), parent: parent?.urn ?? null, sections: [] }
      page.title = all(contentOf(fragment), 'h1')[0]?.textContent ?? page.alias
      page.meta = Object.fromEntries(elements(child(item, 'meta')).filter(e => !elements(e).length)
        .map(e => [e.localName, e.textContent]))
      pages.push(page)
    }
    for (const sub of subfragments(fragment)) addPages(sub, page)
    if (isArticle(fragment)) {
      const nodes = render(fragment, 0, page)
      page.html = nodes.map(toHtml).join('')
      page.text = nodes.map(n => n.textContent).join(' ')
    }
  }
  addPages(doc.documentElement, null)
  return pages
}

export function convert () {
  const input = process.env.DOCDIR_INPUT
  if (!input) throw new Error('set DOCDIR_INPUT to a directory written by docdir interface, e.g. docdir-interface/Spec')
  if ((process.env.DOCDIR_INTERFACE ?? '1') !== '1') throw new Error('this plugin needs interface 1 of DocDir')
  const options = process.env.DOCDIR_OPTIONS ? JSON.parse(readFileSync(process.env.DOCDIR_OPTIONS, 'utf8')) : {}

  const pages = convertDocument(readFileSync(join(input, 'fragment.full.xml'), 'utf8'))
  mkdirSync(join(here, 'generated'), { recursive: true })
  writeFileSync(join(here, 'generated/document.json'), JSON.stringify({ options, pages }))

  const objects = join(here, 'public/objects')
  rmSync(objects, { recursive: true, force: true })
  if (existsSync(join(input, 'objects'))) cpSync(join(input, 'objects'), objects, { recursive: true, dereference: true })
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) convert()
