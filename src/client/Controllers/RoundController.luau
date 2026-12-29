--!strict
local Storage = game:GetService("ReplicatedStorage")
local Protocol = require(Storage:WaitForChild("Shared").Game.RoundProtocol)
local Controller = {}
local callbacks: { () -> () } = {}
local bound: Instance? = nil
local function disposeAll(list:{()->()})
	for _,callback in list do
		xpcall(callback,function(message)
			warn("[RoundController] Cleanup failed",message)
		end)
	end
end
local function clear() disposeAll(callbacks) end
local function bind(state: Instance)
	if bound or state.Name ~= "SurvivalState" then return end; bound = state
	state:GetAttributeChangedSignal("RoundId"):Connect(clear)
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = state:GetAttribute("Phase")
		if phase == "Finished" then clear() end
	end)
end
function Controller.Current(): number?
	local state = Storage:FindFirstChild("SurvivalState")
	return if state then state:GetAttribute("RoundId") :: number? else nil
end
function Controller.Accepts(roundId: any): boolean
	local state = Storage:FindFirstChild("SurvivalState")
	local isolated = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("CombatOnlyTest") == true
	return Protocol.acceptsClient(Controller.Current(), roundId, if state then state:GetAttribute("Phase") else nil, isolated)
end
function Controller.Watch(callback: () -> ())
	table.insert(callbacks, callback)
end
-- Map persists between games. Its replicated scenery does not. Wait for the
-- matching build and bind each view exactly once, even on a late join.
export type Field = {
	state: Instance, map: Instance, roundId: number, valley: boolean,
	ground: Instance, arena: BasePart, animals: Instance, markers: Instance, scenery: Instance,
	active: boolean, cleanup: {()->()},
}
local field: Field? = nil
local mounts: {(Field)->()} = {}
local function stopField()
	local previous=field
	field=nil
	if previous then
		previous.active=false
		disposeAll(previous.cleanup)
		table.clear(previous.cleanup)
	end
end

function Controller.WatchField(mount:(Field)->())
	table.insert(mounts,mount)
	if field then task.spawn(mount,field) end
	if #mounts>1 then return end
	local state=Storage:WaitForChild("SurvivalState")
	local map=workspace:WaitForChild("Map")
	local viewer=game:GetService("Players").LocalPlayer
	local generation=0
	local function sync()
		generation+=1
		local token=generation
		local id,mode=state:GetAttribute("RoundId"),state:GetAttribute("MatchMode")
		local valley=mode=="SingleLane"
		if state:GetAttribute("Phase")~="InProgress" or viewer:GetAttribute("InVillage")
			or typeof(id)~="number" or not mode or mode=="Arena"
			or map:GetAttribute("BattlefieldMode")~=mode or not map:GetAttribute("BattlefieldReady")
			or (valley and map:GetAttribute("StageRoundId")~=id) then
			stopField()
			return
		end
		if field and field.roundId==id then return end
		stopField()
		-- Replication order is not guaranteed. Never retain a WaitForChild
		-- from an old stage for a folder that has already been removed.
		while token==generation do
			local ground=map:FindFirstChild("Ground")
			local arena=ground and ground:FindFirstChild("Arena")
			local scenery=map:FindFirstChild("ShinobiScenery")
			local animals=workspace:FindFirstChild("JungleCamps")
			local markers=map:FindFirstChild("Jungle")
			if ground and arena and arena:IsA("BasePart") and scenery and animals and markers then
				local stage:Field={state=state,map=map,roundId=id,valley=valley,ground=ground,arena=arena,
					scenery=scenery,animals=animals,markers=markers,active=true,cleanup={}}
				field=stage
				for _,render in mounts do task.spawn(render,stage) end
				return
			end
			task.wait(.1)
		end
	end
	for _,attribute in {"RoundId","Phase","MatchMode"} do state:GetAttributeChangedSignal(attribute):Connect(sync) end
	for _,attribute in {"StageRoundId","BattlefieldMode","BattlefieldReady"} do map:GetAttributeChangedSignal(attribute):Connect(sync) end
	viewer:GetAttributeChangedSignal("InVillage"):Connect(sync)
	sync()
end
Storage.ChildAdded:Connect(bind)
local state = Storage:FindFirstChild("SurvivalState"); if state then bind(state) end
return Controller
