--!nocheck
-- Run as a temporary server Script in a solo Studio match with a fresh Zabuza.
-- Leave the hero stationary. Inspect Result and Rolls and stop Play after the test.
assert(game:GetService("RunService"):IsStudio() and #game.Players:GetPlayers()==1)
local S=game.ServerScriptService.Server.Services
local p=game.Players:GetPlayers()[1]
local m=p.Character
local damage=require(S.DamageService)
local attacks=require(S.CombatService)
local progress=require(S.HeroProgressionService)
local demon=require(S.ZabuzaAbilityService)
local function run()
 assert(p:GetAttribute("HeroId")=="Zabuza" and progress.Get(p).Level==1)
 assert(progress.AddXP(p,16200)==24)
 task.wait(.4)
 -- Keep the opposing dummy outside the automated fountain attack volume.
 local platform=Instance.new("Part")
 platform.Anchored=true
 platform.Size=Vector3.new(160,1,160)
 platform.Position=m:GetPivot().Position+Vector3.yAxis*32
 platform.Parent=workspace
 local home=m:GetPivot()
 local origin=home+Vector3.yAxis*36
 m:PivotTo(origin)
 task.wait(.65)
 local old=m.Archivable
 m.Archivable=true
 local target=m:Clone()
 m.Archivable=old
 target.Name="CriticalDummy"
 for _,obj in target:GetDescendants() do
  if obj:IsA("LuaSourceContainer") or obj:IsA("ForceField") then obj:Destroy() end
 end
 target:SetAttribute("TeamId",if p:GetAttribute("TeamId")=="Blue" then "Red" else "Blue")
 target:SetAttribute("EntityKind","Minion")
 target:SetAttribute("HeroId",nil)
 target:SetAttribute("SummonArmor",20)
 target:AddTag("MadaraWoodClone")
 target.HumanoidRootPart.Anchored=true
 target:PivotTo(m.HumanoidRootPart.CFrame*CFrame.new(0,0,-6)*CFrame.Angles(0,math.pi,0))
 local hp=target.Humanoid
 hp.MaxHealth=50000
 hp.Health=50000
 target.Parent=workspace
 task.wait(.4)
 assert(damage.CanDamage(m,target),"invalid target")
 local hits,crits,rolls=0,0,{}
 local connection=damage.Applied.Event:Connect(function(source,victim,dealt,_,kind,crit,raw)
  if source~=m or victim~=target or kind~="Attack" then return end
  hits+=1
  if crit then crits+=1 end
  table.insert(rolls,string.format("%.2f/%.2f",dealt,raw or 0))
  script:SetAttribute("Rolls",table.concat(rolls," "))
  if crit~=(raw~=nil) or (crit and raw<=dealt) then script:SetAttribute("Invalid",true) end
 end)
 assert(attacks.TryAttack(p,1,m)=="Started")
 task.wait(1.6)
 assert(hits==1 and crits==0,"ordinary attack")
 assert(demon.TryCast(p,"ZabuzaDemon",workspace:GetServerTimeNow()))
 task.wait(.85)
 assert(m:GetAttribute("ZabuzaDemon"),"Demon inactive")
 local started=os.clock()
 for id=2,70 do
  if os.clock()-started>18 or crits>=3 then break end
  target:PivotTo(m.HumanoidRootPart.CFrame*CFrame.new(0,0,-6)*CFrame.Angles(0,math.pi,0))
  local result=attacks.TryAttack(p,id,m)
  task.wait(if result=="Started" then .64 else .2)
 end
 task.wait(.8)
 script:SetAttribute("NaturalCrits",crits)
 assert(hits>1,"no demon hits")
 -- Deterministic overkill, back-to-back, and rejected hit checks independent of RNG.
 local prior=crits
 task.wait(1)
 target:SetAttribute("ZabuzaHidden",true)
 assert(damage.ApplyAttack(m,hp,220,true)==0)
 target:SetAttribute("ZabuzaHidden",nil)
 assert(math.abs(damage.ApplyAttack(m,hp,220,true)-220/1.2)<.01)
 task.wait(.12)
 hp.Health=7
 assert(damage.ApplyAttack(m,hp,330,true)==7)
 task.wait(1.2)
 assert(crits==prior+2 and not script:GetAttribute("Invalid"))
 assert(rolls[#rolls]=="7.00/330.00")
 connection:Disconnect()
 target:Destroy()
 m:PivotTo(home)
 platform:Destroy()
end
local ok,err=xpcall(run,debug.traceback)
script:SetAttribute("Result",if ok then "PASS" else tostring(err))
