// Build an isolated StudioTestService place. Never inject these scripts into the release.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { MAP, sources, sync, parse, find, sourceOf } from './sync-map.mjs'

const xml = readFileSync(MAP, 'utf8')
const root = parse(xml)
for (const file of sources()) {
  const item = find(root, file.path)
  if (!item || sourceOf(xml, item) !== file.source) throw new Error('Sync map first: ' + file.path.join('/'))
}
if (process.argv.includes('--street')) {
  const qa = sync(xml, [
    { path: ['ServerScriptService', 'StreetDraft'], cls: 'Script', source: readFileSync('tests/StreetDraft.server.luau', 'utf8') },
  ])
  mkdirSync('build', { recursive: true })
  writeFileSync('build/StreetDraft.rbxlx', qa)
  console.log('Verified release sources. Generated build/StreetDraft.rbxlx')
  process.exit(0)
}
if (process.argv.includes('--training')) {
  const timing = 'Duration=600, Final=60'
  if (xml.split(timing).length !== 2) throw new Error('Check Arena rules')
  const qa = sync(xml.replace(timing, 'Duration=32, Final=6').replace('current.finishedAt+25','current.finishedAt+4'), [
    { path: ['ServerScriptService', 'VillageTraining'], cls: 'Script', source: readFileSync('tests/VillageTraining.server.luau', 'utf8') },
    { path: ['StarterPlayer', 'StarterPlayerScripts', 'VillageTraining'], cls: 'LocalScript', source: readFileSync('tests/VillageTraining.client.luau', 'utf8') },
  ])
  mkdirSync('build', { recursive: true })
  writeFileSync('build/VillageTraining.rbxlx', qa)
  console.log('Verified release sources. Generated build/VillageTraining.rbxlx')
  process.exit(0)
}
// These Studio fixtures still exercise Classic. Never change the release or
// add a client/server bypass for the hidden mode.
if (process.argv.includes('--classic') || process.argv.includes('--clones')) {
  const flag = 'local classicInLobby = false'
  if (xml.split(flag).length !== 2) throw new Error('Check Classic lobby setting')
  const classic = xml.replace(flag, 'local classicInLobby = true')
  const clones = process.argv.includes('--clones')
  const qa = clones ? sync(classic, [
    { path: ['ServerScriptService', 'CloneMaskQA'], cls: 'Script', source: readFileSync('tests/CloneMask.server.luau', 'utf8') },
    { path: ['StarterPlayer', 'StarterPlayerScripts', 'CloneMaskQA'], cls: 'LocalScript', source: readFileSync('tests/CloneMask.client.luau', 'utf8') },
  ]) : classic
  const out = clones ? 'build/arena/CloneMaskQA.rbxlx' : 'build/arena/ClassicQA.rbxlx'
  mkdirSync('build/arena', { recursive: true })
  writeFileSync(out, qa)
  console.log('Verified release sources. Generated ' + out)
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
