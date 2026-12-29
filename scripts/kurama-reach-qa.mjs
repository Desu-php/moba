// node scripts/kurama-reach-qa.mjs [--arena] then Play the copy in Studio.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { MAP, sources, sync, parse, find, sourceOf } from './sync-map.mjs'

const arena = process.argv.includes('--arena')
let xml = readFileSync(MAP, 'utf8')
const root = parse(xml)
for (const file of sources()) {
  const item = find(root, file.path)
  if (!item || sourceOf(xml, item) !== file.source) throw new Error('Sync map first: ' + file.file)
}
// Use the same one-player Arena fixture as the refresh scroll test.
if (arena) {
  for (const check of ['Roster.connectedCount(members)<2', 'eligible<2 and current.phase']) {
    if (xml.split(check).length !== 2) throw new Error('Check Arena fixture: ' + check)
    xml = xml.replace(check, check.replace('<2', '<1'))
  }
}
const qa = readFileSync('tests/kurama/AbilityTargeting.luau', 'utf8')
const setup = arena ? `
local s=game.ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local teams=require(s.TeamService)
local heroes=require(s.HeroService)
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
repeat task.wait(.1) until teams.Host()
local p=teams.Host()
assert(teams.SetLobbyMode(p,"Arena") and teams.StartLobby(p))
repeat task.wait(.1) until state:GetAttribute("Phase")=="SelectingHeroes"
assert(heroes.TrySelect(p,"Neji"))
print("KURAMA QA Arena selected")` : readFileSync('scripts/solo-playtest.server.luau', 'utf8')
  .replace(/^local heroId = .*$/m, 'local heroId = "Neji"')
const result = sync(xml, [
  { path: ['ServerScriptService', 'NejiSolo'], cls: 'Script', source: setup },
  { path: ['ServerScriptService', 'ReachQA'], cls: 'Script', source: qa },
  { path: ['StarterPlayer', 'StarterPlayerScripts', 'ReachQA'], cls: 'LocalScript', source: qa },
])
const out = arena ? 'build/KuramaArenaQA.rbxlx' : 'build/KuramaReachQA.rbxlx'
mkdirSync('build', { recursive: true })
writeFileSync(out, result)
console.log('Open ' + out + ' in Studio, press Play and check Output for KURAMA QA ALL PASS.')
