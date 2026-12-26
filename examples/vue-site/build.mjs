// Entry point of the plugin, called by DocDir with DOCDIR_INPUT, DOCDIR_OPTIONS and DOCDIR_OUT
import { build } from 'vite'
import { convert } from './convert.mjs'

convert()
await build({ build: { outDir: process.env.DOCDIR_OUT ?? 'dist', emptyOutDir: true } })
