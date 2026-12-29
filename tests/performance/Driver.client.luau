--!nonstrict
local boot=os.clock()
local Run=game:GetService("RunService")
assert(Run:IsStudio())
local R=game.ReplicatedStorage
local p=game.Players.LocalPlayer
local hub=R:WaitForChild("Perf07")
local state=R:WaitForChild("SurvivalState")
local window,peak,finish=require(R:WaitForChild("PerfWindow"))(script)
local effects=p.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers"):WaitForChild("Fx")
local core=require(effects.Core)
local lightning=require(effects.Lightning)
local monitor=Run.PreRender:Connect(function() peak(core.count()) end)
local stages={}
local function stamp(name)
	script:SetAttribute(name,math.round((os.clock()-boot)*1000))
end
hub.OnClientEvent:Connect(function(name,epoch)
	if name=="stop" then
		monitor:Disconnect()
		finish()
		script:SetAttribute("Done",true)
		return
	end
	if name=="draft" then
		R.HeroSelection:FireServer("OrangeNinja",epoch,"Confirm")
	elseif name=="back" then
		state.ArenaReturn:FireServer("ChangeMode",epoch)
	else
		window(name)
		if name:find("spawn") then stamp("hero"..epoch) end
		if name:find("cast") then
			local origin=p.Character:GetPivot().Position
			local at=workspace:GetServerTimeNow()
			for i=1,8 do
				local angle=math.pi*i/4
				lightning.burst(script,origin+Vector3.new(math.cos(angle)*7,0,math.sin(angle)*7),2,at)
			end
		end
	end
end)
if not game:IsLoaded() then game.Loaded:Wait() end
repeat task.wait(.1) until p.Character and p:GetAttribute("InVillage")
stamp("loaded")
hub:FireServer("ready")
