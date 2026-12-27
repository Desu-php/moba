-- Studio Play client, after selecting Madara. Nothing is attached to the player.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning() and run:IsClient(), "Use the Studio Play client")
local player = game.Players.LocalPlayer
local hero = assert(player.Character)
assert(hero:GetAttribute("HeroId") == "Madara", "Select Madara first")
local combat = game.ReplicatedStorage.Shared.Combat
local controllers = player.PlayerScripts.Client.Controllers
local Rig = require(combat.RigJoints)
local Poses = require(combat.HeroPoses)
local Casts = require(combat.MadaraCastPoses)
local Motion = require(controllers.MadaraMotion)
local CastMotion = require(controllers.CastMotion)
local Gunbai = require(controllers.MadaraGunbaiMotion)
assert(type(Casts.resolve)=="function" and type(Motion.gesture)=="function", "Load the current build")

local copy = Instance.new("Model")
local function exercise()
	Rig.copyBody(hero, copy)
	local joints = Rig.Collect(copy)
	assert(#joints == 15 and copy.Head.Transparency == 0)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "HeroAppearance", copy
	local fan = assert(hero.HeroAppearance:FindFirstChild("Gunbai"), "Wait for costume"):Clone()
	local weld, grip = fan.FormVisualWeld, fan:GetAttribute("GripOffset")
	weld.Part0, weld.C0 = copy.UpperTorso, fan:GetAttribute("CosmeticOffset")
	fan.Parent = folder
	local checked, shortest = 0, math.huge

	-- Forward kinematics from actual attachments, in root space. The detached
	-- copy never enters Workspace or touches the player's active animations.
	local function sample(key, pose, held)
		Motion.update(copy, copy, 100, 1/60, key)
		assert(weld.Part0 == (if held then copy.RightHand else copy.UpperTorso), key)
		local frames = {[copy.HumanoidRootPart]=CFrame.identity}
		for pass=1,15 do
			local more = false
			for _,entry in joints do
				local j = entry.joint
				local p,q,a,b
				if j:IsA("AnimationConstraint") then
					p,q = j.Attachment0.Parent,j.Attachment1.Parent
					a,b = j.Attachment0.CFrame,j.Attachment1.CFrame
				else
					p,q,a,b = j.Part0,j.Part1,j.C0,j.C1
				end
				if frames[q] then continue end
				if not frames[p] then more=true;continue end
				local r = pose[entry.key]
				local off = if r then CFrame.Angles(r[1],r[2],r[3]) else CFrame.identity
				if r and r[4] then off = CFrame.new(r[5] or 0,r[4],r[6] or 0)*off end
				frames[q] = frames[p]*a*off*b:Inverse()
			end
			if not more then break end
		end
		local gripFrame = frames[weld.Part0]*weld.C0*grip:Inverse()
		local expected = if held then frames[copy.RightHand]*Gunbai.held else frames[copy.UpperTorso]*Gunbai.rest
		assert((gripFrame.Position-expected.Position).Magnitude<.001, key.." detached grip")
		local n = 0
		for part,frame in frames do
			assert(frame.Position.Magnitude < 8, part.Name)
			n += 1
		end
		assert(n==16)
		-- Check the blade centreline against the real head, chest and arms.
		-- The blade is wider than this line. This is not an exact surface test.
		for _,limb in {copy.Head,copy.UpperTorso,copy.LeftUpperArm,copy.LeftLowerArm,copy.LeftHand,copy.RightUpperArm,copy.RightLowerArm} do
			local relative = frames[limb]:ToObjectSpace(gripFrame)
			for step=10,36,2 do
				local v = relative*Vector3.new(0,step/10,0)
				local d = Vector3.new(math.abs(v.X),math.abs(v.Y),math.abs(v.Z)) - limb.Size*.5
				local gap = math.max(d.X,d.Y,d.Z)
				shortest = math.min(shortest,gap)
				assert(gap>0,key.." blade crossed "..limb.Name)
			end
		end
		checked += 1
	end
	for _,moving in {false,true} do
		local travel = if moving then "Run" else "Idle"
		sample(travel,Poses.sample(travel,.12,0),false)
		for serial=1,4 do
			for i=0,100 do
				local pose = assert(Poses.melee("Madara",serial,i/100,.36))
				if moving then Poses.useStride(pose,i/100) end
				sample("Punch1",pose,true)
			end
		end
		for _,key in {"GunbaiGuard","GreatFireLine","GreatFireFront","DragonFlames","AshConceal",
			"WoodClones","MadaraSusanoo","MadaraEye","TengaiShinsei"} do
			for i=0,20 do
				local t = i/20
				local pose = Casts.apply(key,t,Poses.sample(key,t,t))
				local clip = CastMotion.sample("Madara",key,t)
				if clip then
					for joint,frame in clip do
						local x,y,z = frame:ToEulerAnglesXYZ()
						pose[joint] = {x,y,z,frame.Position.Y}
					end
				end
				if moving then Poses.useStride(pose,t) end
				sample(key,pose,key=="GunbaiGuard")
			end
		end
	end
	return {samples=checked,joints=#joints,minimumCentrelineGap=shortest,detailed=hero.HeroAppearance:GetAttribute("MadaraDetailed")}
end
local ok,result = pcall(exercise)
copy:Destroy()
assert(ok,result)
return game.HttpService:JSONEncode(result)
