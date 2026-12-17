--!nonstrict
-- Studio integration test. In a disposable solo match as blue Itachi, run
-- this file on Server, then Client. Stop Play to discard the fixture.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning())
local rs=game.ReplicatedStorage
local players=game.Players
local p=players.LocalPlayer or players:GetPlayers()[1]
assert(#players:GetPlayers()==1 and p:GetAttribute("TeamId")=="Blue" and p:GetAttribute("HeroId")=="Itachi")
assert(rs.SurvivalState:GetAttribute("Phase")=="InProgress")
local c=p.Character
if run:IsServer() then
 assert(not workspace:FindFirstChild("GenjutsuVictim"))
 local pos=Vector3.new(-260,130,120)
 local floor=Instance.new("Part")
 floor.Name="GenjutsuTestFloor"
 floor.Size=Vector3.new(80,2,60)
 floor.Anchored=true
 floor.Position=pos-Vector3.new(0,4,0)
 floor.Parent=workspace
 c:PivotTo(CFrame.lookAt(pos,pos+Vector3.xAxis))
 local d=Instance.new("Model")
 d.Name="GenjutsuVictim"
 local root=Instance.new("Part")
 root.Name="HumanoidRootPart"
 root.Size=Vector3.new(3,6,3)
 root.CFrame=CFrame.new(pos+Vector3.xAxis*18)
 root.Parent=d
 d.PrimaryPart=root
 local h=Instance.new("Humanoid")
 h.RequiresNeck=false
 h.MaxHealth=100000
 h.Health=h.MaxHealth
 h.Parent=d
 d:SetAttribute("TeamId","Red")
 d:SetAttribute("EntityKind","Hero")
 d:SetAttribute("HeroId","Madara")
 d:SetAttribute("RoundId",p:GetAttribute("RoundId"))
 d:SetAttribute("LifeId",1)
 d.Parent=workspace
 root:SetNetworkOwner(nil)
 return "Target ready"
end

local d=assert(workspace:WaitForChild("GenjutsuVictim",5))
local seq=1000
local replies={}
local fire=false
local conn=rs.HeroAbility.OnClientEvent:Connect(function(m)
 if m.kind=="Result" then replies[m.requestId]=m end
 if m.id=="Amaterasu" then fire=true end
end)
local function cast(id)
 seq+=1
 rs.HeroAbility:FireServer(seq,c,id,if id=="ItachiFlame" then d:GetPivot().Position else d,p:GetAttribute("RoundId"))
 task.wait(.4)
 local result=assert(replies[seq],id.." missing reply")
 assert(result.accepted,id.." rejected: "..result.reason)
end
local function check()
 for _,v in {"level 30","refresh","nocd off"} do rs.DeveloperCommand:FireServer(v);task.wait(.35) end
 cast("ItachiPaper")
 cast("ItachiFlame")
 cast("ItachiTsuki")
 task.wait(3.4)
 assert(fire and d:GetAttribute("SoulHeld") and d.HumanoidRootPart.Anchored,"paper interrupted the combo")
 local health=d.Humanoid.Health
 task.wait(3.7)
 assert(d.Humanoid.Health<health and not d:GetAttribute("SoulHeld") and not d.HumanoidRootPart.Anchored,"channel cleanup")
 -- Repeat the same hold without the spell cooldown. Every application
 -- must be accepted and the last timer must own the final release.
 for _,v in {"refresh","nocd on"} do rs.DeveloperCommand:FireServer(v);task.wait(.35) end
 cast("ItachiPaper")
 cast("ItachiPaper")
 cast("ItachiPaper")
 task.wait(3.2)
 assert(d:GetAttribute("SoulHeld"),"first expiry released a later hold")
 task.wait(.7)
 assert(not d:GetAttribute("SoulHeld"),"stuck after final expiry")
 cast("ItachiUtakata")
 local deadline=assert(d:GetAttribute("SleepUntil"))
 cast("ItachiDark")
 assert(d:GetAttribute("SleepUntil")>=deadline,"shorter sleep truncated the longer one")
 cast("ItachiBind")
 assert(d:GetAttribute("SasukeGenjutsuUntil"),"missing attack bonus")
end
local ok,err=pcall(check)
conn:Disconnect()
rs.DeveloperCommand:FireServer("nocd off")
assert(ok,err)
return "PASS Itachi genjutsu overlaps, repeated holds, channel cleanup and sleep"
