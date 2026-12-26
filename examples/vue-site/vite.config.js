import vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'

export default defineConfig({
  // the website works in any directory of a server
  base: './',
  plugins: [vue()]
})
