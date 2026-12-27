-- Studio Edit command bar. Use detached instances so no match or player accounts are required.
local function verify(source)
 local fixture = Instance.new("ModuleScript")
 local start = assert(source:find("local Controller = {}", 1, true))
 fixture.Source = [=[
local tick
local function connect(_,fn) tick=fn end
local RunService={Heartbeat={Connect=connect},PreRender={Connect=connect}}
local function fighter(id, team, kind)
 local m=Instance.new("Model")
 local root=Instance.new("Part",m)
 root.Name="HumanoidRootPart"
 local hp=Instance.new("Humanoid",m)
 hp.Health=75
 for k,v in {TeamId=team,RoundId=1,EntityKind=kind or "Hero",Mana=30,MaxMana=60} do m:SetAttribute(k,v) end
 return {UserId=id,Character=m,DisplayName="Tester",FindFirstChild=function() end,
  GetAttribute=function(_,k) return m:GetAttribute(k) end}
end
local me,ally,foe=fighter(1,"A"),fighter(2,"A"),fighter(3,"B")
local Players={LocalPlayer=me,PlayerRemoving={Connect=connect},GetPlayers=function() return {me,ally,foe} end,
 GetPlayerByUserId=function(_,id) if id==3 then return foe end end}
local Input={}
local Touch={heroRow=function() return 0 end}
local Heroes={}
local Collection={GetTagged=function() return {} end}
local Visibility={presentation=function() return 0 end}
local CameraRules={view=function() end,intersects=function() return true end}
local profiles={Test={barHeight=2,name="Camp"}}
local Identity={cloneOwnerId=function(m) return m:GetAttribute("SummonOwner") end}
local state=Instance.new("Folder")
state:SetAttribute("Phase","InProgress")
state:SetAttribute("RoundId",1)
local ReplicatedStorage={FindFirstChild=function() return state end}
local groups=Instance.new("Folder")
local workspace={CurrentCamera=Instance.new("Camera"),GetServerTimeNow=function() return 10 end,
 FindFirstChild=function(_,name) return groups:FindFirstChild(name) end}
local function add(name,kind)
 local folder=Instance.new("Folder",groups)
 folder.Name=name
 local m=fighter(4,"B",kind).Character
 m.Parent=folder
 return m
end
local clone=add("HeroSummons","Summon")
clone:SetAttribute("SummonOwner",3)
local camp=add("JungleCamps","Minion")
camp:SetAttribute("ForestKind","Test")
camp:SetAttribute("CampPatience",50)
]=] .. source:sub(start):gsub("return Controller%s*$","") .. [=[
Controller.Start()
local function check(m,name,show)
 local plate=assert(m.HumanoidRootPart:FindFirstChild(name),name)
 assert(plate.HP.Visible and plate.HP.Fill.Size.X.Scale==.75,name.." HP")
 assert(plate.MP.Visible==show,name.." MP")
 if show then assert(plate.MP.Fill.Size.X.Scale==.5) end
 if not show and Input.PreferredInput==Enum.PreferredInput.KeyboardAndMouse then
  assert(plate.Size.Y.Offset==plate.HP.Position.Y.Offset+plate.HP.Size.Y.Offset)
 end
end
for _,mode in {Enum.PreferredInput.KeyboardAndMouse,Enum.PreferredInput.Touch} do
 Input.PreferredInput=mode
 for _,value in {0,30,60} do
  foe.Character:SetAttribute("Mana",value)
  tick(.2)
  check(me.Character,"SelfVitals",true)
  check(ally.Character,"AllyVitals",true)
  check(foe.Character,"EnemyVitals",false)
  check(clone,"EnemyVitals",false)
  local timer=camp.HumanoidRootPart.EnemyVitals.CampPatience
  assert(timer.Visible and timer.Fill.Size.X.Scale==.5)
 end
 ally.Character:SetAttribute("TeamId","B")
 tick(.2)
 check(ally.Character,"EnemyVitals",false)
 ally.Character:SetAttribute("TeamId","A")
 tick(.2)
 check(ally.Character,"AllyVitals",true)
end
for _,obj in {me.Character,ally.Character,foe.Character,groups,state,workspace.CurrentCamera} do obj:Destroy() end
return "PASS desktop/touch, self, ally, enemy, clone, camp, MP changes and team swap"
]=]
 local ok,result=pcall(require,fixture)
 fixture:Destroy()
 assert(ok,tostring(result))
 print(result)
end
verify(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EnemyVitalsController.Source)
