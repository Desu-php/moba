--!strict
-- One XZ broad phase. Membership never implies a valid hit or a visible target.
local size = require(game.ReplicatedStorage.Shared.Config.MinionConfig).SpatialCellSize
type Entry = {root: BasePart, hp: Humanoid, key: Vector3?, order: number}
local entries: {[Model]: Entry} = {}
-- Share the registry entry. Dense searches avoid a second hash lookup per
-- candidate, and lane steering can still iterate the same model keys.
local cells: {[Vector3]: {[Model]: Entry}} = {}
local serial = 0
local Grid = {cells = cells}
@native
local function cell(p: Vector3): Vector3
 if p.X~=p.X or p.Z~=p.Z then return Vector3.zero end
 return Vector3.new(math.floor(p.X/size),0,math.floor(p.Z/size))
end
local function move(m: Model, e: Entry, key: Vector3?)
 if key == e.key then return end
 if e.key then
  local old = cells[e.key]
  old[m] = nil
  if not next(old) then cells[e.key] = nil end
 end
 e.key = key
 if key then
  local bucket = cells[key]
  if not bucket then
   bucket = {}
   cells[key] = bucket
  end
  bucket[m] = e
 end
end
function Grid.remove(m: Model)
 local e = entries[m]
 if e then
  move(m,e,nil)
  entries[m] = nil
 end
end
function Grid.track(m: Model, root: BasePart, hp: Humanoid)
 local e = entries[m]
 if not e then
  serial += 1
  local created: Entry = {root=root,hp=hp,key=nil,order=serial}
  entries[m] = created
  e=created
 end
 e.root,e.hp = root,hp
 move(m,e,cell(root.Position))
end
function Grid.touch(m: Model)
 local e = entries[m]
 if e then move(m,e,cell(e.root.Position)) end
end
local nextAt = 0
-- An optional battlefield constraint may repair an escaped body before
-- its new position is indexed. Do not scan the registry a second time.
type Boundary = (Model,BasePart)->()
local boundary: Boundary? = nil
function Grid.setBoundary(check: Boundary?)
 boundary = check
end
function Grid.refresh(now: number)
 if now < nextAt then return end
 nextAt = now + .05
 debug.profilebegin("NPC.Grid")
 local check = boundary
 for m,e in entries do
  if not m.Parent or not e.root.Parent or not e.hp.Parent then Grid.remove(m)
  elseif e.hp.Health>0 then
   if check then check(m,e.root) end
   move(m,e,cell(e.root.Position))
  else move(m,e,nil) end
 end
 debug.profileend()
end
function Grid.near(p: Vector3, radius: number, visit: (Model, BasePart, number)->())
 -- Pad the broad phase for movement between ticks. Callers test exact live distances.
 if radius>256 then
  for m,e in entries do if m.Parent and e.hp.Health>0 then visit(m,e.root,e.order) end end
  return
 end
 local r = radius + 4
 local minZ,maxZ = math.floor((p.Z-r)/size),math.floor((p.Z+r)/size)
 for x=math.floor((p.X-r)/size),math.floor((p.X+r)/size) do
  for z=minZ,maxZ do
   local bucket = cells[Vector3.new(x,0,z)]
   if bucket then
    for m,e in bucket do
     if m.Parent and e.hp.Health>0 then visit(m,e.root,e.order) end
    end
   end
  end
 end
end
-- Non-fighter summons and training targets can enter before FighterStateService.
local function discover(item: Instance)
 if not item:IsA("Humanoid") and item.Name~="HumanoidRootPart" then return end
 local m = item.Parent
 if not m or not m:IsA("Model") or entries[m] then return end
 local hp,root = m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
 if hp and root and root:IsA("BasePart") then Grid.track(m,root,hp) end
end
workspace.DescendantAdded:Connect(discover)
workspace.DescendantRemoving:Connect(function(item)
 if item:IsA("Model") then Grid.remove(item) end
end)
for _,item in workspace:GetDescendants() do if item:IsA("Humanoid") then discover(item) end end
function Grid.count(): (number, number)
 local n,c=0,0
 for m,e in entries do
  local kind=m:GetAttribute("EntityKind")
  if (kind=="Minion" or kind=="Summon") and e.hp.Health>0 and m.Parent then
   n+=1
   if m:GetAttribute("NpcSkin") or m:HasTag("MadaraWoodClone") then c+=1 end
  end
 end
 return n,c
end
return Grid
