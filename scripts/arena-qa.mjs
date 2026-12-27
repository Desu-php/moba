// Build an isolated StudioTestService place. Never inject these scripts into the release.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { MAP, sources, sync, parse, find, sourceOf } from './sync-map.mjs'

const xml = readFileSync(MAP, 'utf8')
const root = parse(xml)
for (const file of sources()) {
  const item = find(root, file.path)
  if (!item || sourceOf(xml, item) !== file.source) throw new Error('Sync map first: ' + file.path.join('/'))
}
const timing = 'Duration=600, Final=60'
if (xml.split(timing).length !== 2) throw new Error('Check ArenaRules duration')
const qa = sync(xml.replace(timing, 'Duration=23, Final=6'), [
  { path: ['ServerScriptService', 'NetworkQA'], cls: 'Script', source: readFileSync('tests/Arena.server.luau', 'utf8') },
  { path: ['StarterPlayer', 'StarterPlayerScripts', 'NetworkQA'], cls: 'LocalScript', source: readFileSync('tests/Arena.client.luau', 'utf8') },
])
mkdirSync('build/arena', { recursive: true })
writeFileSync('build/arena/ArenaNetworkTest.rbxlx', qa)
console.log('Verified release sources. Generated build/arena/ArenaNetworkTest.rbxlx')
