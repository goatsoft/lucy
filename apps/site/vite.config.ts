import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { extname, join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import aurora from '@goatsoft/aurora-unplugin/vite'
import { gruff } from '@goatsoft/gruff'
import tailwindcss from '@tailwindcss/vite'
import vue from '@vitejs/plugin-vue'
import AutoImport from 'unplugin-auto-import/vite'
import IconsResolver from 'unplugin-icons/resolver'
import Icons from 'unplugin-icons/vite'
import Components from 'unplugin-vue-components/vite'
import type { Plugin } from 'vite'
import { defineConfig, searchForWorkspaceRoot } from 'vite'
import { VueRouterAutoImports } from 'vue-router/unplugin'
import VueRouter from 'vue-router/vite'
import { withSlash } from './src/lib/slash.ts'

const here = fileURLToPath(new URL('.', import.meta.url))
const root = searchForWorkspaceRoot(here)
const docs = join(root, 'docs')
const REPO = 'https://github.com/goatsoft/lucy'

/** Decision records, plans and the pesde docs/intro shim stay out of the website. */
const internal = [join(docs, 'adr'), join(docs, 'plans')]
const excludedFiles = new Set([join(docs, 'intro.md')])

/** `docs/components.md` → `/docs/components`; a folder's `index.md` or `README.md` is the folder. */
function route(file: string): string | undefined {
  if (!file.startsWith(`${docs}/`) || !file.endsWith('.md') || excludedFiles.has(file) || internal.some(dir => file.startsWith(`${dir}/`))) return undefined
  const path = relative(docs, file).replace(/\.md$/, '').replace(/(^|\/)(index|README)$/, '')
  return `/docs${path ? `/${path}` : ''}`
}

function pages(dir = docs): { file: string, route: string }[] {
  return readdirSync(dir).flatMap((name) => {
    const file = join(dir, name)
    if (statSync(file).isDirectory()) return pages(file)
    const path = route(file)
    return path ? [{ file, route: path }] : []
  })
}

/**
 * Makes `vite preview` answer like GitHub Pages: a page path without its trailing slash
 * redirects to the folder, and an unknown path gets 404.html. Without this, preview
 * serves the home page for those paths and the page hydrates with mismatches.
 */
function pagesPreview(): Plugin {
  return {
    name: 'lucy:pages-preview',
    configurePreviewServer(server) {
      const dist = resolve(server.config.root, server.config.build.outDir)
      server.middlewares.use((req, res, next) => {
        const [path = '/', query] = (req.url ?? '/').split('?')
        if (extname(path)) return next()
        if (existsSync(join(dist, path, 'index.html'))) {
          if (path.endsWith('/')) return next()
          res.statusCode = 301
          res.setHeader('Location', `${path}/${query ? `?${query}` : ''}`)
          res.end()
          return
        }
        res.statusCode = 404
        res.setHeader('Content-Type', 'text/html')
        res.end(readFileSync(join(dist, '404.html')))
      })
    },
  }
}

export default defineConfig({
  plugins: [
    // Animated backgrounds: .aurora files, checked at build time, CSS fallback inlined.
    aurora(),
    // Pages from src/pages, and every Markdown file under the repo's docs/ as /docs/….
    VueRouter({
      root: here,
      routesFolder: [{ src: `${here}src/pages` }, { src: docs, path: 'docs/', exclude: ['**/adr/**', '**/plans/**', '**/intro.md'] }],
      extensions: ['.vue', '.md'],
      dts: process.env['VITEST'] ? false : `${here}src/typed-router.d.ts`,
      extendRoute(node) {
        if (node.fullPath.endsWith('/README')) node.path = node.path.replace(/\/?README$/, '')
      },
    }),
    ...gruff({
      root,
      // Links between docs pages end in a slash, like the pages' addresses (the sidebar's come from the router).
      route: (file) => {
        const path = route(file)
        return path && withSlash(path)
      },
      pages: () => pages(),
      repoUrl: `${REPO}/blob/main/`,
      // Docs pages get the docs layout; snippets in src/content render bare, for the landing page.
      layout: (id) => (id.includes('/src/content/') ? null : 'DocPage'),
    }),
    // `LUCY_DEBUG_HYDRATION=1 pnpm site:build` explains hydration mismatches in the console.
    vue({ include: [/\.vue$/, /\.md$/], features: { prodHydrationMismatchDetails: process.env['LUCY_DEBUG_HYDRATION'] === '1' } }),
    tailwindcss(),
    AutoImport({
      imports: ['vue', VueRouterAutoImports, { '@vueuse/core': ['useEventListener', 'useWindowScroll'] }],
      dts: process.env['VITEST'] ? false : `${here}src/auto-imports.d.ts`,
      vueTemplate: true,
    }),
    Components({
      dirs: [`${here}src/components`],
      extensions: ['vue', 'md'],
      include: [/\.vue$/, /\.vue\?vue/, /\.md$/],
      dts: process.env['VITEST'] ? false : `${here}src/components.d.ts`,
      resolvers: [IconsResolver({ prefix: 'i', enabledCollections: ['lucide-extended', 'lucide', 'simple-icons'], alias: { lx: 'lucide-extended', lc: 'lucide', si: 'simple-icons' } })],
    }),
    Icons({ compiler: 'vue3', scale: 1 }),
    pagesPreview(),
  ],
  resolve: {
    alias: [
      { find: '~', replacement: root },
      { find: /^@\//, replacement: `${here}src/` },
    ],
  },
  ssr: { noExternal: ['reka-ui'] },
  server: { fs: { allow: [root] } },
})
