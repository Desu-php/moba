// Isolated StudioTestService fixtures. Exercise the normal two-seat village
// queue and the production exchange remote. No changes to the release XML.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { MAP, sync, sources, parse, find, sourceOf } from './sync-map.mjs'

export function buildArenaLoot(mode) {
  const out = { RefreshQA: 'RefreshQA', LootQA: 'ArtifactsQA', LootDuel: 'ArtifactsDuel' }[mode]
  if (!out) throw Error('Unknown loot fixture')
  let xml = readFileSync(MAP, 'utf8')
  const tree = parse(xml)
  const edits = new Map([
    ['src/server/Services/ArenaService.luau', [
      ['buff=math.random(1,#A.Scrolls)', 'buff=A.RefreshScroll'],
      ['lastStep+A.interval(A.Duration)', 'lastStep+6'],
    ]],
    ['src/shared/Game/ArenaRules.luau', [['Duration=600, Final=60', 'Duration=42, Final=6']]],
    ['src/shared/Game/ArenaLoot.luau', [
      ['First=15, Interval=30', 'First=10, Interval=4'],
      ['Events={300,480}', 'Events={22,29}'],
    ]],
    ['src/server/Services/ArenaLootService.luau', [
      // Keep the generated drops clear of the .83-radius respawn ring.
      ['rng:NextNumber(.46,.86)*zone', 'rng:NextNumber(.46,.64)*zone'],
      ['pool[rng:NextInteger(1,#pool)],pos,now,true',
       'if now-started<13 then "Mirror" elseif now-started<17 then "JoninVest" else "AnbuMask",pos,now,true'],
    ]],
  ])
  const changed = sources().filter(file => {
    for (const [from,to] of edits.get(file.file) ?? []) {
      if (file.source.split(from).length !== 2) throw Error('Unexpected source in ' + file.file + ' for ' + from)
      file.source = file.source.replace(from,to)
    }
    edits.delete(file.file)
    const item = find(tree,file.path)
    return !item || sourceOf(xml,item) !== file.source
  })
  if (edits.size) throw Error('Missing fixture targets')
  const inject = (name,cls,source) => changed.push({
    path: cls === 'LocalScript' ? ['StarterPlayer','StarterPlayerScripts',name] : ['ServerScriptService',name],
    cls, source: readFileSync('tests/'+source+'.luau','utf8'),
  })
  inject(mode,'Script','ArenaLoot.server')
  inject('CheckRefresh','ModuleScript','ArenaRefresh.server')
  if (mode !== 'RefreshQA') {
    inject('CheckDuel','ModuleScript','ArenaLootDuel.server')
    inject('CheckExchange','LocalScript','ArenaLoot.client')
  }
  xml = sync(xml,changed)
  mkdirSync('build/arena',{recursive:true})
  const file = 'build/arena/'+out+'.rbxlx'
  writeFileSync(file,xml)
  console.log(file + ' / StudioTestService:ExecuteMultiplayerTestAsync(2,"'+mode+'")')
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  buildArenaLoot(process.argv.includes('--duel') ? 'LootDuel' : 'LootQA')
}
