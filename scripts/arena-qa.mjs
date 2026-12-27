// Build an isolated StudioTestService place. Never inject these scripts into the release.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { MAP, sources, sync, parse, find, sourceOf } from './sync-map.mjs'

const xml = readFileSync(MAP, 'utf8')
const root = parse(xml)
for (const file of sources()) {
  const item = find(root, file.path)
  if (!item || sourceOf(xml, item) !== file.source) throw new Error('Sync map first: ' + file.path.join('/'))
}
if (process.argv.includes('--clones')) {
  const qa = sync(xml, [
    { path: ['ServerScriptService', 'CloneMaskQA'], cls: 'Script', source: readFileSync('tests/CloneMask.server.luau', 'utf8') },
    { path: ['StarterPlayer', 'StarterPlayerScripts', 'CloneMaskQA'], cls: 'LocalScript', source: readFileSync('tests/CloneMask.client.luau', 'utf8') },
  ])
  mkdirSync('build/arena', { recursive: true })
  writeFileSync('build/arena/CloneMaskQA.rbxlx', qa)
  console.log('Verified release sources. Generated build/arena/CloneMaskQA.rbxlx')
  process.exit(0)
}
if (process.argv.includes('--refresh')) {
  let solo = xml
  for (const [from, to] of [
    ['Roster.connectedCount(members)<2', 'Roster.connectedCount(members)<1'],
    ['eligible<2 and current.phase', 'eligible<1 and current.phase'],
    ['buff=math.random(1,#A.Scrolls)', 'buff=A.RefreshScroll'],
    ['lastStep+A.interval(A.Duration)', 'lastStep+7'],
  ]) {
    if (solo.split(from).length !== 2) throw new Error('Check Arena refresh fixture: ' + from)
    solo = solo.replace(from, to)
  }
  const qa = sync(solo, [
    { path: ['ServerScriptService', 'RefreshQA'], cls: 'Script', source: readFileSync('tests/ArenaRefresh.server.luau', 'utf8') },
  ])
  mkdirSync('build/arena', { recursive: true })
  writeFileSync('build/arena/RefreshQA.rbxlx', qa)
  console.log('Verified release sources. Generated build/arena/RefreshQA.rbxlx')
  process.exit(0)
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
