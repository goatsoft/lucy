/**
 * Checks that the pesde and Forest package manifests stay in sync, only ship the
 * Luau library (no specs, src/Testing, ADRs, plans or repo tooling), and that
 * agent skills never include ADRs or plans.
 *
 *   node scripts/check-package.ts
 */
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

const ROOT = join(import.meta.dirname, '..')
const problems: string[] = []

function read(rel: string): string {
  const full = join(ROOT, rel)
  if (!existsSync(full)) {
    problems.push(`missing required file: ${rel}`)
    return ''
  }
  return readFileSync(full, 'utf8')
}

if (existsSync(join(ROOT, 'wally.toml'))) {
  problems.push('wally.toml must not exist (Lucy ships on pesde and Forest)')
}

const pesde = read('pesde.toml')
const forestRaw = read('forest.json')
const forestIgnore = read('.forestignore')
const pluginRaw = read('plugins/lucy/.claude-plugin/plugin.json')

const pesdeVersion = pesde.match(/^version\s*=\s*"([^"]+)"/m)?.[1]
const forest = forestRaw ? (JSON.parse(forestRaw) as { version?: string; root?: string; platform?: string }) : {}
const plugin = pluginRaw ? (JSON.parse(pluginRaw) as { version?: string }) : {}

if (!pesdeVersion) problems.push('pesde.toml: missing version')
if (!forest.version) problems.push('forest.json: missing version')
if (pesdeVersion && forest.version && pesdeVersion !== forest.version) {
  problems.push(`version mismatch: pesde.toml (${pesdeVersion}) != forest.json (${forest.version})`)
}
if (pesdeVersion && plugin.version && pesdeVersion !== plugin.version) {
  problems.push(`version mismatch: pesde.toml (${pesdeVersion}) != plugins/lucy/.claude-plugin/plugin.json (${plugin.version})`)
}

if (forest.platform !== 'roblox') problems.push(`forest.json: platform must be "roblox" (got ${String(forest.platform)})`)
if (forest.root !== 'src/init.luau') problems.push(`forest.json: root must be "src/init.luau" (got ${String(forest.root)})`)

// Verify pesde.toml includes only allow library files and explicitly exclude specs and Testing.
const includesBlock = pesde.match(/^includes\s*=\s*\[([\s\S]*?)\]/m)?.[1] ?? ''
const includes = [...includesBlock.matchAll(/"([^"]+)"/g)].map(m => m[1] as string)
const allowedIncludes = new Set([
  'pesde.toml',
  'README.md',
  'LICENSE',
  'default.project.json',
  'docs/**/*.md',
  '!docs/adr/**',
  '!docs/plans/**',
  'src/**/*.luau',
  '!src/**/*.spec.luau',
  '!src/Testing/**',
])
for (const entry of includes) {
  if (!allowedIncludes.has(entry)) {
    problems.push(`pesde.toml: unexpected includes entry "${entry}" (only the Luau library and public docs may ship)`)
  }
}
for (const required of [
  'pesde.toml',
  'README.md',
  'LICENSE',
  'docs/**/*.md',
  '!docs/adr/**',
  '!docs/plans/**',
  'src/**/*.luau',
  '!src/**/*.spec.luau',
  '!src/Testing/**',
]) {
  if (!includes.includes(required)) {
    problems.push(`pesde.toml: includes must contain "${required}"`)
  }
}

// Verify .forestignore excludes specs, Testing, ADRs and plans.
const ignoreLines = new Set(
  forestIgnore
    .split('\n')
    .map(l => l.trim())
    .filter(l => l && !l.startsWith('#')),
)
for (const required of ['**/*.spec.luau', 'Testing/', 'src/Testing/', 'docs/', 'adr/', 'plans/']) {
  if (!ignoreLines.has(required)) {
    problems.push(`.forestignore: must exclude "${required}"`)
  }
}

// Verify ADRs and plans never leak into plugins/lucy/skills/.
function checkSkillsDir(dir: string): void {
  if (!existsSync(dir)) return
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const full = join(dir, entry.name)
    if (entry.isDirectory()) {
      if (entry.name === 'adr' || entry.name === 'plans') {
        problems.push(`internal folder leaked into skills: ${full}`)
      } else {
        checkSkillsDir(full)
      }
    }
  }
}
checkSkillsDir(join(ROOT, 'plugins', 'lucy', 'skills'))

if (problems.length > 0) {
  process.stderr.write(`package check failed:\n${problems.map(p => `  - ${p}\n`).join('')}`)
  process.exit(1)
}
process.stdout.write(`package: pesde.toml, forest.json and .forestignore ok (v${pesdeVersion})\n`)
