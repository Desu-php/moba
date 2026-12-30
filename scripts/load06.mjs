// Studio only. Build from the same release and probes as performance-qa.
import {execFileSync} from 'node:child_process'
import {readFileSync,writeFileSync} from 'node:fs'
import {MAP,parse,sourceOf,find,sync} from './sync-map.mjs'
const [mode,option]=process.argv.slice(2)
if(!['soak','arena','lane','short','chat'].includes(mode)) throw Error('Choose soak | arena | lane | short | chat')
const fallback=option==='--fallback'
execFileSync(process.execPath,['scripts/performance-qa.mjs','--quick',...(fallback?['--fallback']:[])],{stdio:'inherit'})
const xml=readFileSync('build/Perf07-current-quick'+(fallback?'-fallback':'')+'.rbxlx','utf8')
const root=parse(xml),patches=[]
function edit(path,change){
  path=path.split('.')
  const item=find(root,path),old=sourceOf(xml,item),source=change(old)
  if(!source || source===old) throw Error('Stale probe '+path.join('.'))
  patches.push({path,source})
}
const arena=mode==='arena',chat=mode==='chat',soak=chat||mode==='soak',lane=mode==='lane'
if(arena||lane){
  const release=readFileSync(MAP,'utf8')
  edit('ReplicatedStorage.Shared.Game.ArenaRules',()=>sourceOf(release,find(parse(release),['ReplicatedStorage','Shared','Game','ArenaRules'])))
}
edit('ServerScriptService.Perf07Server',src=>{
  const order=chat?Array(30).fill('SingleLane'):soak?['SingleLane','SingleLane','Arena','SingleLane','SingleLane','Arena','SingleLane','SingleLane','SingleLane','SingleLane']:arena?['Arena']:lane?['SingleLane']:['SingleLane','Arena']
  src=src.replace('{"SingleLane","Arena"}',JSON.stringify(order).replace('[','{').replace(']','}'))
  if(soak) src=src.replace('task.wait(6)',`task.wait(6)
        if i>=${chat?30:1} then
            mark("rest60_"..i,i)
            task.wait(54)
        end`)
  if(soak||lane||arena) {
    const a=src.indexOf('assert(dev.Execute(p,"level 30"))'),b=src.indexOf('waitFor("results"')
    if(a<0||b<=a)throw Error('Check driver')
    const scene=lane?`assert(dev.Execute(p,"level 30"))
            local seen,attempts,moved,dead={},{},0,0
            local begin=os.clock()
            for minute=1,10 do
                if not phase("InProgress") then break end
                mark("lane"..minute,i)
                if minute<3 then
                    local ok,msg=ability.TryCast(p,100000+minute,p.Character,"ShadowClones")
                    script:SetAttribute("cast"..minute,tostring(ok).."/"..tostring(msg))
                    send("flash",minute)
                end
                repeat
                    for m,u in ai.GetAll() do
                        seen[m]=true
                        if u.recoveryPending and not attempts[m] then attempts[m]=u.root.Position
                        elseif not u.recoveryPending and attempts[m] then
                            if (u.root.Position-attempts[m]).Magnitude>0.1 then moved+=1 end
                            attempts[m]=nil
                        end
                    end
                    for m in attempts do if not ai.GetAll()[m] then attempts[m]=nil dead+=1 end end
                    task.wait(.1)
                until os.clock()-begin>=minute*60 or not phase("InProgress")
                local n=0 for _ in seen do n+=1 end
                script:SetAttribute("seen",n) script:SetAttribute("moved",moved) script:SetAttribute("lost",dead)
                script:SetAttribute("shots",shots) script:SetAttribute("impacts",impacts)
            end
            if phase("InProgress") then script:SetAttribute("forced",true) bases.Get("Red").humanoid.Health=0 end`:`task.wait(2)
            bases.Get("Red").humanoid.Health=0`
    src=src.slice(0,a)+scene+'\n        else\n'+(arena?`            local begin=os.clock()
            for minute=1,10 do
                mark("arena"..minute,i)
                if p.Character then
                    local ok,msg=ability.TryCast(p,100000+minute,p.Character,"ShadowClones")
                    script:SetAttribute("cast"..minute,tostring(ok).."/"..tostring(msg))
                    if ok then send("flash",minute) end
                end
                repeat task.wait(.1) until os.clock()-begin>=minute*60 or not phase("InProgress")
                if not phase("InProgress") then break end
            end`:'            mark("arena"..i,i)')+'\n        end\n        '+src.slice(b)
  }
  if(chat) src=src.replace('task.wait(4)\n\t\tsend("back"','task.wait(1.5)\n\t\tsend("back"').replace('task.wait(2)\n            bases.Get','task.wait(1)\n            bases.Get')
  return src.replace('mark("spawn"..i,i)\n\t\ttask.wait(3)','mark("spawn"..i,i)\n\t\ttask.wait('+(arena?'.1':chat?'1':'3')+')')
    .replace('send("draft",epoch)','script:SetAttribute("select"..i,math.round((os.clock()-t)*1000)) send("draft",epoch)')
})
edit('StarterPlayer.StarterPlayerScripts.Perf07Client',src=>src
  .replace('if name:find("cast") then','if name=="flash" or name:find("cast") then')
  .replace('hub.OnClientEvent',`local draftNumber=0
local tDraft
p:GetAttributeChangedSignal("HeroSelectionOpen"):Connect(function()
    if p:GetAttribute("HeroSelectionOpen") and tDraft then
        draftNumber+=1
        script:SetAttribute("draft"..draftNumber,math.round((os.clock()-tDraft)*1000))
        tDraft=nil
    end
end)
hub.OnClientEvent`)
  .replace('window(name)','if name:find("^load") then tDraft=os.clock() end if name~="flash" then window(name) end'))
edit('ReplicatedStorage.PerfWindow',src=>src.replace('local cpu =',`local gpu={}
    local canGPU=isClient and pcall(function() return Stats.RenderGPUFrameTime end)
    local cpu =`).replace('table.sort(jobs)','table.sort(jobs) table.sort(gpu)')
  .replace('n=#dt,','gpu95=if #gpu>0 then q(gpu,.95) else nil, n=#dt,')
  .replace('if count>0 then',`gpu={}
            if isClient then
                local p=game.Players.LocalPlayer
                data.gui=#p.PlayerGui:GetDescendants()
                data.view=tostring(workspace.CurrentCamera.ViewportSize)
            end
            if count>0 then`)
  .replace('if isClient and #dt','if canGPU and Stats.RenderGPUFrameTime>0 then table.insert(gpu,Stats.RenderGPUFrameTime*1000) end if isClient and #dt'))
edit('StarterPlayer.StarterPlayerScripts.Client.Controllers.HeroSelectionController',src=>src
  .replace('Portraits.draw(face,hero.id)',`local begin=os.clock()
  Portraits.draw(face,hero.id)
  script:SetAttribute("draw"..hero.id,(os.clock()-begin)*1000)`))
const out='build/Load06-'+mode+(fallback?'-fallback':'')+'.rbxlx'
const result=sync(xml,patches)
const tree=parse(result)
for(const {path,source} of patches){
  if(sourceOf(result,find(tree,path))!==source) throw Error('Readback failed: '+path.join('.'))
}
const driver=sourceOf(result,find(tree,['ServerScriptService','Perf07Server']))
const client=sourceOf(result,find(tree,['StarterPlayer','StarterPlayerScripts','Perf07Client']))
if(!driver.includes('script:SetAttribute("select"') || !client.includes('name~="flash"') ||
   (soak && !driver.includes('rest60_')) || (arena && !driver.includes('task.wait(.1)')) ||
   ((arena||lane) && !driver.includes('minute=1,10'))) throw Error('Recheck QA driver markers')
writeFileSync(out,result)
console.log(out)
