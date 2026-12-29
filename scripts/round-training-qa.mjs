// node scripts/round-training-qa.mjs [out] — test copy only, no changes to release.
import {sources,parse,find,sync,sourceOf,MAP} from './sync-map.mjs'
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
const xml=readFileSync(MAP,'utf8')
const root=parse(xml)
const files=sources()
const pair=process.argv.includes('--pair')
const recovery=process.argv.includes('--recovery')
if(pair&&recovery) throw Error('Use either --pair or --recovery')
const arena=files.find(f=>f.path.at(-1)==='ArenaRules')
if(!recovery) arena.source=arena.source.replace('Duration=600, Final=60',pair?'Duration=30, Final=6':'Duration=12, Final=4')
for(const [kind,cls,path] of [['server','Script',['ServerScriptService']],['client','LocalScript',['StarterPlayer','StarterPlayerScripts']]]){
  const name=pair?(kind==='server'?'rounds/Runner':'rounds/Driver'):
    recovery&&kind==='server'?'RoundRecovery':'RoundTraining'
  files.push({source:readFileSync('tests/'+name+'.'+kind+'.luau','utf8'),cls,path:[...path,pair?'RoundTests':'RoundTraining']})
}
const out=process.argv.slice(2).find(a=>!a.startsWith('--'))??
  (pair?'build/Stage03Pair.rbxlx':recovery?'build/Stage03Recovery.rbxlx':'build/Stage03.rbxlx')
if (!/^build\/[\w-]+\.rbxlx$/.test(out)) throw Error('Use a test copy under build/')
mkdirSync('build',{recursive:true})
writeFileSync(out,sync(xml,files.filter(f=>{const item=find(root,f.path);return !item||sourceOf(xml,item)!==f.source})))
console.log('Ready',out)
