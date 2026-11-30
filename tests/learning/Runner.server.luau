--!strict
assert(game:GetService("RunService"):IsStudio())
local Players=game:GetService("Players")
local Replicated=game:GetService("ReplicatedStorage")
local services=game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Match=require(services.MatchService)
local Progression=require(services.HeroProgressionService)
local Ability=require(services.AbilityService)
local remote=Instance.new("RemoteEvent"); remote.Name="LearningTestDriver"; remote.Parent=Replicated
local replies: { [Player]: any }={}
remote.OnServerEvent:Connect(function(player: Player,id: number,data: any) replies[player]={id=id,data=data} end)
local count,serial=0,0
local function check(name: string,value: boolean) assert(value,name); count+=1; print("[LearningTests] PASS: "..name) end
local function waitFor(predicate: () -> boolean,seconds: number,name: string)
	local limit=os.clock()+seconds
	repeat if predicate() then return end; task.wait(.02) until os.clock()>=limit
	error("Timeout: "..name)
end
local function command(player: Player,expectedLevel: number): any
	serial+=1; local id=serial; remote:FireClient(player,id,expectedLevel)
	waitFor(function() return replies[player]~=nil and replies[player].id==id end,5,"client inspection")
	return replies[player].data
end
local function profile(player: Player) local p=Progression.Get(player); assert(p); return p end
local ok,failure=xpcall(function()
	waitFor(function() return #Players:GetPlayers()==2 and Match.GetState()~=nil end,90,"two clients")
	local state=Match.GetState(); assert(state); state.phase="Preparing"; state.preparationEnds=0
	waitFor(function() return state.phase=="InProgress" end,15,"match start")
	state.startedAt=workspace:GetServerTimeNow()+10000; state.nextWaveAt=workspace:GetServerTimeNow()+10000
	require(services.JungleService).Stop(); require(Replicated.Shared.Config.TowerConfig).Range=0; require(services.TowerService).CancelAll()
	local a,b=table.unpack(Players:GetPlayers())
	waitFor(function() return a.Character~=nil and b.Character~=nil and a.Character:GetAttribute("LifeId")~=nil and b.Character:GetAttribute("LifeId")~=nil end,20,"characters")
	task.wait(.3)
    check("fixture uses the default hero",a:GetAttribute("HeroId")=="OrangeNinja" and b:GetAttribute("HeroId")=="OrangeNinja")
    local first=command(a,1)
    check("clones are granted on spawn",first.cloneRank==1 and first.clonesVisible and first.manualPoints==nil)
    check("Rasengan is still hidden",first.qRank==0 and not first.canUseRasengan and not first.rasenganVisible)
    local cast,reason=Ability.TryCast(a,1,a.Character,"Rasengan")
    check("server enforces the unlock level",not cast and reason=="Unlearned")
    Progression.AddXP(a,450)
    local fourth=command(a,4)
    check("multi-level jump updates both branches",fourth.level==4 and fourth.cloneRank==2 and profile(a).Learned.Gamakichi==1)
    check("the second player stays level one",profile(b).Level==1 and profile(b).Learned.ShadowClones==1)
    Progression.AddXP(a,550)
    local sixth=command(a,6)
    check("Rasengan appears at level six",sixth.level==6 and sixth.qRank==1 and sixth.rasenganVisible and sixth.canUseRasengan)
    check("the unlocked technique casts",Ability.HandleRequest(a,2,a.Character,"Rasengan",state.roundId))
    Progression.AddXP(a,100000)
    Progression.AddXP(a,100000)
    local last=command(a,30)
    check("cap reached once",last.level==30 and last.cloneRank==4 and last.qRank==3 and last.manualPoints==nil)
    local old=a.Character :: Model
    local humanoid=old:FindFirstChildOfClass("Humanoid") :: Humanoid
    humanoid.Health=0
    waitFor(function() return a.Character~=nil and a.Character~=old and a.Character:GetAttribute("LifeId")~=nil end,12,"respawn")
    local respawn=command(a,30)
    check("respawn retains the ranks",respawn.level==30 and respawn.qRank==3 and respawn.cloneRank==4)
    Progression.ResetPlayer(a)
    local reset=command(a,1)
    check("fresh match restores starting kit",reset.level==1 and reset.cloneRank==1 and reset.qRank==0 and not reset.rasenganVisible)
	print("[LearningTests] ALL PASS: "..count.." integration checks"); return "passed"
end,function(message) return debug.traceback(tostring(message),2) end)
if not ok then warn("[LearningTests] FAILED after "..count..": "..tostring(failure)) end
