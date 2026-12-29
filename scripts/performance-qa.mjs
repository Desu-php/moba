// Build an isolated Studio load test from the complete, already synced map.
// The revision is optional, e.g. node scripts/performance-qa.mjs --ref=0cae69f
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {parse, find, sync, sourceOf, sources, MAP} from './sync-map.mjs'

const args=process.argv.slice(2)
const ref=args.find(a=>a.startsWith('--ref='))?.slice(6)
const fallback=args.includes('--fallback')
const quick=args.includes('--quick')
const peers=args.includes('--peers')
if(peers && quick) throw Error('Choose --peers or --quick')
if (ref!==undefined && !/^[a-f0-9]{7,40}$/.test(ref)) throw Error('Expected a Git SHA')
const xml=ref ? execFileSync('git',['show',ref+':'+MAP],{encoding:'utf8',maxBuffer:128*1024*1024}) : readFileSync(MAP,'utf8')
const root=parse(xml)
const files=[]
let denied=0
for(const f of sources()) {
  const item=find(root,f.path)
  if (!item) {
    if(ref) continue
    throw Error('Missing from map: '+f.file)
  }
  const source=sourceOf(xml,item)
  if(!ref && source!==f.source) throw Error('Sync full map first: '+f.file)
  let next=source
  if(f.path.at(-1)==='ArenaRules'){
    if(!next.includes('Duration=600, Final=60')) throw Error('Check test round clock')
    next=next.replace('Duration=600, Final=60','Duration=18, Final=6')
  }
  if(fallback && f.path[0]==='StarterPlayer'){
    next=next.replace(/(?:\bAssets|\bAssetService|game:GetService\("AssetService"\)):CreateEditable(?:Mesh|Image)\(/g,()=>{
      denied++
      return 'perfDenied('
    })
    if(next!==source) next='local function perfDenied(...) return nil end\n'+next
  }
  if(next!==source) files.push({...f,source:next})
}
if(fallback && !denied) throw Error('No editable asset calls found')
for(const [cls,path,name] of [
  ['Script',['ServerScriptService','Perf07Server'],peers?'Peers.server':'Driver.server'],
  ['LocalScript',['StarterPlayer','StarterPlayerScripts','Perf07Client'],peers?'Peers.client':'Driver.client'],
  ['ModuleScript',['ReplicatedStorage','PerfWindow'],'Window'],
]){
  if(find(root,path)) throw Error('Probe in release: '+path.join('.'))
  let source=readFileSync('tests/performance/'+name+'.luau','utf8')
  if(quick && cls==='Script'){
    const modes='{"SingleLane","SingleLane","SingleLane","Arena"}'
    if(!source.includes(modes)) throw Error('Review quick test modes')
    source=source.replace(modes,'{"SingleLane","Arena"}')
  }
  files.push({cls,path,source})
}
mkdirSync('build',{recursive:true})
const out='build/Perf07-'+(ref||'current')+(quick?'-quick':'')+(peers?'-peers':'')+(fallback?'-fallback':'')+'.rbxlx'
writeFileSync(out,sync(xml,files))
console.log('Ready',out,'client API allocation sites forced to nil:',denied)
