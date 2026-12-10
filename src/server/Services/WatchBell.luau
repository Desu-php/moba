--!strict
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Damage = require(script.Parent.DamageService)
local Fighters = require(script.Parent.FighterStateService)
local Progress = require(script.Parent.HeroProgressionService)
local Teams = require(script.Parent.TeamService)

local Bell = {}
local function part(model: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
 local p = Instance.new("Part")
 p.Name = name
 p.Size = size
 p.Anchored = true
 p.CanCollide = false
 p.CanTouch = false
 p.Position = position
 p.Color = color
 p.Material = Enum.Material.Metal
 p.Parent = model
 return p
end

function Bell.ground(owner: Model, root: BasePart): Vector3?
 local ray = RaycastParams.new()
 ray.FilterDescendantsInstances = {owner}
 ray.RespectCanCollide = true
 local hit = workspace:Raycast(root.Position, -Vector3.yAxis * 8, ray)
 if not hit or hit.Normal.Y < .6 then return nil end
 local surface = hit.Instance:FindFirstAncestorOfClass("Model")
 if surface and surface:FindFirstChildOfClass("Humanoid") then return nil end
 return hit.Position
end

function Bell.place(player: Player, owner: Model, floor: Vector3, folder: Folder)
 local bell = Instance.new("Model")
 bell.Name = "Дозорный колокольчик"
 local round, realm = owner:GetAttribute("RoundId"), owner:GetAttribute("ObitoRealm")
 bell:SetAttribute("RoundId", round)
 bell:SetAttribute("TeamId", Teams.GetId(owner))
 bell:SetAttribute("ObitoRealm", realm)
 bell:SetAttribute("EntityKind", "WatchBell")
 local brass = Color3.fromRGB(221,167,71)
 local root = part(bell,"HumanoidRootPart",Vector3.new(1.3,1.25,1.3),floor+Vector3.yAxis*1.35,brass)
 root.Shape = Enum.PartType.Ball
 bell.PrimaryPart = root
 part(bell,"Clapper",Vector3.one*.4,floor+Vector3.yAxis*.68,brass).Shape=Enum.PartType.Ball
 part(bell,"Wire",Vector3.new(4,.07,.07),floor+Vector3.yAxis*2,brass)
 for _, side in {-1,1} do
  part(bell,"Stake",Vector3.new(.16,2.1,.16),floor+Vector3.new(side*2,1.05,0),Color3.fromRGB(92,66,46))
 end
 local hp = Instance.new("Humanoid")
 hp.RequiresNeck = false
 hp.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
 hp.MaxHealth = 1
 hp.Health = 1
 hp.Parent = bell
 bell.Parent = folder
 -- The tripwire is visible during arming. Only enemy heroes in this realm trigger it.
 local expires = workspace:GetServerTimeNow()+12
 task.spawn(function()
  task.wait(.75)
  while bell.Parent and hp.Health > 0 and workspace:GetServerTimeNow() < expires do
   local match, profile = Teams.GetState(), Progress.Get(player)
   if not match or match.phase ~= "InProgress" or match.roundId ~= round or player.Character ~= owner
    or not Damage.CanAct(owner) or not profile or not profile.Owned.WatchBell then break end
   for _, opponent in Players:GetPlayers() do
    local target = opponent.Character
    local tr = if target then target:FindFirstChild("HumanoidRootPart") else nil
    if not target or not tr or not tr:IsA("BasePart") or (tr.Position-root.Position).Magnitude > 8
     or target:FindFirstChildOfClass("ForceField") or not Damage.CanDamage(bell,target) then continue end
    local sight = RaycastParams.new()
    sight.FilterDescendantsInstances = {bell,target,owner}
    sight.RespectCanCollide = true
    if workspace:Raycast(root.Position,tr.Position-root.Position,sight) then continue end
    local deadline = workspace:GetServerTimeNow()+1.5
    target:SetAttribute("BellSlowUntil",deadline)
    Fighters.RefreshWalkSpeed(target)
    task.delay(1.5,function()
     if target.Parent and target:GetAttribute("BellSlowUntil")==deadline then
      target:SetAttribute("BellSlowUntil",nil)
      Fighters.RefreshWalkSpeed(target)
     end
    end)
    local signal = Instance.new("Part")
    signal.Size = Vector3.one
    signal.Shape = Enum.PartType.Ball
    signal.Anchored = true
    signal.CanCollide = false
    signal.CanTouch = false
    signal.CanQuery = false
    signal.Color = brass
    signal.Material = Enum.Material.Neon
    signal.Position = root.Position
    signal.Parent = folder
    game:GetService("TweenService"):Create(signal,TweenInfo.new(.35),{Size=Vector3.one*6,Transparency=1}):Play()
    local chime = Instance.new("Sound")
    chime.SoundId = "rbxasset://sounds/volume_slider.ogg"
    chime.PlaybackSpeed = 1.6
    chime.Volume = .6
    chime.RollOffMaxDistance = 50
    chime.Parent = signal
    chime:Play()
    Debris:AddItem(signal,1)
    bell:Destroy()
    return
   end
   task.wait(.1)
  end
  bell:Destroy()
 end)
end
return Bell
