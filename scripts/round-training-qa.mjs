// node scripts/round-training-qa.mjs [out] — test copy only, no changes to release.
import {sources,parse,find,sync,sourceOf,MAP} from './sync-map.mjs'
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
const xml=readFileSync(MAP,'utf8')
const root=parse(xml)
const files=sources()
const bots=process.argv.includes('--bots')
const pair=process.argv.includes('--pair')
const party=process.argv.includes('--party')
const recovery=process.argv.includes('--recovery')
if([pair,party,recovery,bots].filter(Boolean).length>1) throw Error('Choose one of --pair, --party, --bots or --recovery')
if(party){
  // Four local clients, two deterministic duos. Only the copy under build/
  // reads a fixture attribute in place of Roblox's read-only PartyId.
  const adapter=files.find(f=>f.file==='src/server/Services/VillageParty.luau')
  const provider=/(function Party\.id\(player: Player\): string\s+)return player\.PartyId(?=\s+end)/
  if(!adapter||!provider.test(adapter.source)) throw Error('Check the VillageParty.id test adapter')
  adapter.source=adapter.source.replace(provider,'$1return (player:GetAttribute("TestParty") or "") :: string')
}
const arena=files.find(f=>f.path.at(-1)==='ArenaRules')
if(bots && !process.argv.includes('--full')) arena.source=arena.source.replace('Duration=600, Final=60','Duration=100, Final=30')
if(!recovery && !bots) arena.source=arena.source.replace('Duration=600, Final=60',pair?'Duration=30, Final=6':'Duration=12, Final=4')
for(const [kind,cls,path] of [['server','Script',['ServerScriptService']],['client','LocalScript',['StarterPlayer','StarterPlayerScripts']]]){
  const name=bots&&kind==='server'?'TrainingMatch':pair||party?(kind==='server'?'rounds/Runner':'rounds/Driver'):
    recovery&&kind==='server'?'RoundRecovery':'RoundTraining'
  const source=readFileSync('tests/'+name+'.'+kind+'.luau','utf8')
  const preset=bots && kind==='server' && process.argv.includes('--arena-only') ? 'script:SetAttribute("ArenaOnly",true)\n' : ''
  files.push({source:preset+source,cls,path:[...path,pair||party?'RoundTests':'RoundTraining']})
}
const out=process.argv.slice(2).find(a=>!a.startsWith('--'))??
  (bots?'build/TrainingMatch.rbxlx':party?'build/Stage03Party.rbxlx':pair?'build/Stage03Pair.rbxlx':recovery?'build/Stage03Recovery.rbxlx':'build/Stage03.rbxlx')
if (!/^build\/[\w-]+\.rbxlx$/.test(out)) throw Error('Use a test copy under build/')
mkdirSync('build',{recursive:true})
writeFileSync(out,sync(xml,files.filter(f=>{const item=find(root,f.path);return !item||sourceOf(xml,item)!==f.source})))
console.log('Ready',out)
