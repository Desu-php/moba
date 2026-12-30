// Generate only an isolated Studio multiplayer fixture. Keep the full map untouched.
// node scripts/load06-peers.mjs
// game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(4,"PerfSingleLane4")
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
import {parse,find,sync,sourceOf,sources,MAP} from './sync-map.mjs'

const xml=readFileSync(MAP,'utf8')
const root=parse(xml)
const files=[]
for(const f of sources()){
  const item=find(root,f.path)
  if(!item || item.cls!==f.cls || sourceOf(xml,item)!==f.source)
    throw Error('Sync full map first: '+f.file)
  if(f.path.at(-1)==='ArenaRules'){
    const source=f.source.replace('Duration=600, Final=60','Duration=120, Final=8')
    if(source===f.source) throw Error('Check Arena clock')
    files.push({...f,source})
  }
}
if(files.length!==1) throw Error('Expected one ArenaRules')
for(const [cls,path,name] of [
  ['Script',['ServerScriptService','Load06Server'],'LoadPeers.server'],
  ['LocalScript',['StarterPlayer','StarterPlayerScripts','Load06Client'],'LoadPeers.client'],
  ['ModuleScript',['ReplicatedStorage','PerfWindow'],'Window'],
]){
  if(find(root,path)) throw Error('Unexpected probe in release: '+path.join('.'))
  const source=readFileSync('tests/performance/'+name+'.luau','utf8').replaceAll('\r\n','\n')
  files.push({cls,path,source})
}
const output=sync(xml,files)
const tree=parse(output)
for(const f of files){
  const item=find(tree,f.path)
  if(!item || item.cls!==f.cls || sourceOf(output,item)!==f.source) throw Error(f.path.join('.'))
}
mkdirSync('build',{recursive:true})
writeFileSync('build/Load06-peers.rbxlx',output)
console.log('Ready build/Load06-peers.rbxlx. Use PerfSingleLane2/4/6/8/10 or PerfArena2/4/6/8. Arena clock 120 s.')
