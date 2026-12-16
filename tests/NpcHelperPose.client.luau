-- Solo Studio, OrangeNinja. Measure the pose loop on the same four helpers.
assert(game.RunService:IsStudio() and game.RunService:IsClient())
local p=game.Players.LocalPlayer
local views=require(p.PlayerScripts.Client.Controllers.NpcViews)
local poses=require(game.ReplicatedStorage.Shared.Combat.HeroPoses)
local models={}
for i=1,4 do
 local m=assert(views.helper(p.Character,"SagePreparationClone",workspace))
 m:PivotTo(p.Character:GetPivot()*CFrame.new(4*i-10,0,5))
 table.insert(models,m)
end
local function sample(cached)
 local t=os.clock()
 for frame=1,60 do
  for _,m in models do
   local pose=poses.sample("RasenganHelper",frame/60,frame/60)
   if cached then
    for _,entry in views.joints(m) do
     local a=pose[entry.key]
     if a then entry.joint.Transform=CFrame.Angles(a[1],a[2],a[3]) end
    end
   else
    for _,joint in m:GetDescendants() do
     if joint:IsA("Motor6D") then
      local a=pose[joint.Name]
      if a then joint.Transform=CFrame.Angles(a[1],a[2],a[3]) end
     end
    end
   end
  end
 end
 return (os.clock()-t)*1000/60
end
local scans,cache={},{}
for i=0,7 do
 local a,b
 if i%2==0 then a=sample(false);b=sample(true) else b=sample(true);a=sample(false) end
 if i>0 then table.insert(scans,a);table.insert(cache,b) end
 task.wait()
end
table.sort(scans);table.sort(cache)
script:SetAttribute("ScanMs",scans[4])
script:SetAttribute("CacheMs",cache[4])
for _,m in models do views.giveBack(m) end
