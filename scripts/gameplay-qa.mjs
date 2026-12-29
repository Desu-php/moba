// Build only isolated test places. No fixtures, altered clocks or scripts in the release.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { MAP, sources, sync, parse, find, sourceOf } from './sync-map.mjs'
const target = process.argv[2] ?? 'ArenaFinal'
const path = 'build/gameplay/' + target + '.rbxlx'
if (!['ArenaFinal', 'ValleyPace', 'ValleyHud'].includes(target)) throw Error(target)
let xml = readFileSync(MAP, 'utf8')
const root = parse(xml)
xml = sync(xml, sources().filter(f => {
  const prev = find(root, f.path)
  return !prev || sourceOf(xml, prev) !== f.source
}))
if (target === 'ArenaFinal') {
  for (const [original, replacement] of [
    ['Duration=600, Final=60', 'Duration=45, Final=18'],
    ['lastStep+A.interval(A.Duration)', 'lastStep+4'],
    ['scrollAt=now+A.interval(deadline-now)', 'scrollAt=now+3'],
    ['buff=math.random(1,#A.Scrolls)', 'buff=buff%#A.Scrolls+1'],
    ['if not pickup and now>=scrollAt-A.Warning then', 'if not pickup and now>=scrollAt-1.5 then'],
    ['Events={300,480}', 'Events={21,25}'],
  ]) {
    if (xml.split(original).length !== 2) throw Error(original)
    xml = xml.replace(original, replacement)
  }
}
xml = sync(xml, [{path:['ServerScriptService',target],cls:'Script',source:readFileSync('tests/'+target+'.server.luau','utf8')}])
if (target === 'ValleyPace') xml = sync(xml, [{
  path:['StarterPlayer','StarterPlayerScripts',target],cls:'LocalScript',source:readFileSync('tests/'+target+'.client.luau','utf8')
}])
mkdirSync('build/gameplay',{recursive:true})
writeFileSync(path,xml)
console.log(path)
