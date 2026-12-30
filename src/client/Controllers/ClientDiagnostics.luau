--!strict
-- Only presentation milestones and coarse health samples. No IDs or event labels
-- from content providers, no client claims about combat, currency or outcomes.
local RS=game:GetService("ReplicatedStorage")
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Assets=game:GetService("ContentProvider")
local remote:RemoteEvent?=nil
local ready=false
local function report(kind:string,value:any?,epoch:any?)
	local channel=remote
	if channel then channel:FireServer(kind,value,epoch)
	elseif kind=="Village" then ready=true end
end
local function start()
	local errors,frames,slow,elapsed=0,0,0,0
	Assets.AssetFetchFailed:Connect(function() errors=math.min(1000,errors+1) end)
	local channel=RS:WaitForChild("ClientDiagnostics",30)
	if not channel or not channel:IsA("RemoteEvent") then return end
	remote=channel
	local camera=workspace.CurrentCamera
	local size=if camera then camera.ViewportSize else Vector2.zero
	local device="Other"
	if Input.TouchEnabled and Input.PreferredInput==Enum.PreferredInput.Touch then
		device=if math.min(size.X,size.Y)>=600 then "Tablet" else "Phone"
	elseif Input.PreferredInput==Enum.PreferredInput.KeyboardAndMouse then device="PC" end
	report("Device",device,nil)
	if ready then report("Village",nil,nil) end
	Run.PreRender:Connect(function(dt)
		elapsed+=dt
		frames+=1
		if dt>1/30 then slow+=1 end
		if elapsed<60 then return end
		report("Health",{math.round(1000*slow/frames)/10,errors},nil)
		errors,frames,slow,elapsed=0,0,0,0
	end)
end
return {report=report,start=start}
