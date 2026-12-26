#!/usr/bin/env node
// Writes a list of all titles as website and as JSON, see tests/default.nix
import { execFileSync } from 'node:child_process'
import { cpSync, readFileSync, writeFileSync } from 'node:fs'

const { DOCDIR_DOCUMENT, DOCDIR_INPUT, DOCDIR_INTERFACE, DOCDIR_OPTIONS, DOCDIR_OUT } = process.env
if (DOCDIR_INTERFACE !== '1') throw new Error(`unknown interface ${DOCDIR_INTERFACE}`)

const options = JSON.parse(readFileSync(DOCDIR_OPTIONS, 'utf8'))
const list = execFileSync('saxon', [`${DOCDIR_INPUT}/fragment.full.xml`, 'titles.xslt'], { encoding: 'utf8' })
writeFileSync(`${DOCDIR_OUT}/index.html`, `<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>${options.title}</title></head><body>${list}</body></html>
`)
writeFileSync(`${DOCDIR_OUT}/site.json`, JSON.stringify({ document: DOCDIR_DOCUMENT, options }))
cpSync(`${DOCDIR_INPUT}/objects`, `${DOCDIR_OUT}/objects`, { recursive: true, dereference: true })
