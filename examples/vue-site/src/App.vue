<script setup>
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { options, pages } from '../generated/document.json'

const title = options.title ?? pages[0].title
const target = ref('')
const search = ref('')

// #/<urn> is a page or a fragment of a page
const readHash = () => { target.value = decodeURIComponent(location.hash.replace(/^#\/?/, '')) }
const page = computed(() =>
  pages.find(p => p.urn === target.value) ??
  pages.find(p => p.html.includes(`id="${target.value}"`)) ??
  pages[0])

const hits = computed(() => {
  const words = search.value.toLowerCase().split(/\s+/).filter(Boolean)
  return words.length ? pages.filter(p => words.every(w => p.text.toLowerCase().includes(w))) : pages
})

const show = async () => {
  document.title = page.value.title === title ? title : `${page.value.title} – ${title}`
  await nextTick()
  const element = page.value.urn === target.value ? null : document.getElementById(target.value)
  element ? element.scrollIntoView() : window.scrollTo(0, 0)
}

watch(target, show)
onMounted(() => {
  window.addEventListener('hashchange', readHash)
  readHash()
  show()
})
onUnmounted(() => window.removeEventListener('hashchange', readHash))
</script>

<template>
  <div class="layout">
    <nav aria-label="Contents">
      <a class="title" href="#/">{{ title }}</a>
      <input v-model="search" type="search" placeholder="Search" aria-label="Search">
      <p v-if="!hits.length">No results</p>
      <ul>
        <li v-for="p in hits" :key="p.urn">
          <a :href="`#/${p.urn}`" :aria-current="p === page ? 'page' : undefined">{{ p.title }}</a>
          <ul v-if="p === page && p.sections.length">
            <li v-for="s in p.sections" :key="s.urn" :style="{ paddingLeft: `${s.level - 1}em` }">
              <a :href="`#/${s.urn}`">{{ s.title }}</a>
            </li>
          </ul>
        </li>
      </ul>
    </nav>
    <main>
      <!-- the HTML comes from the document, not from visitors -->
      <div :key="page.urn" v-html="page.html" />
    </main>
  </div>
</template>
