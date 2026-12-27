// Points each plugin at its package's latest release: the newest vX.Y.Z tag of its repository, and that version.
// Run by .github/workflows/sync.yml; writes .claude-plugin/marketplace.json only when something changed.
import { readFileSync, writeFileSync } from 'node:fs'

const file = '.claude-plugin/marketplace.json'
const market = JSON.parse(readFileSync(file, 'utf8'))
const headers = { accept: 'application/vnd.github+json', 'user-agent': 'skills-sync' }
if (process.env.GITHUB_TOKEN) headers.authorization = `Bearer ${process.env.GITHUB_TOKEN}`

const newer = (a, b) => {
  for (let i = 0; i < 3; i++) if (a[i] !== b[i]) return a[i] > b[i]
  return false
}

let changed = false
for (const plugin of market.plugins) {
  // One that lives here has no repository of its own to follow.
  if (typeof plugin.source === 'string') continue
  const res = await fetch(`https://api.github.com/repos/${plugin.source.repo}/tags?per_page=100`, { headers })
  if (res.status === 404) {
    // A package listed before its repository is public: it stays at its ref until the repository and the tag exist.
    console.log(`${plugin.name}: ${plugin.source.repo} not found, left at ${plugin.source.ref}`)
    continue
  }
  if (!res.ok) throw new Error(`${plugin.source.repo}: ${res.status}`)
  let latest = null
  for (const { name } of await res.json()) {
    const m = /^v(\d+)\.(\d+)\.(\d+)$/.exec(name) // releases only: no pre-release tags
    if (!m) continue
    const v = m.slice(1).map(Number)
    if (!latest || newer(v, latest.v)) latest = { name, v }
  }
  if (!latest || latest.name === plugin.source.ref) continue
  console.log(`${plugin.name}: ${plugin.source.ref} → ${latest.name}`)
  plugin.source.ref = latest.name
  plugin.version = latest.v.join('.')
  changed = true
}
if (changed) writeFileSync(file, JSON.stringify(market, null, 2) + '\n')
