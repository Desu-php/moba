-- Run on the Studio Play server. Creates a repeatable presentation fixture away from the lanes.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsRunning())
local V=game.ServerScriptService.Server.Services
local S=game.ReplicatedStorage.Shared
local folder=workspace:FindFirstChild("HeroSummons") or Instance.new("Folder")
folder.Name="HeroSummons"
folder.Parent=workspace
for _,item in folder:GetChildren() do
	if item:GetAttribute("MotionFixture") then item:Destroy() end
end
local count=0
local function place(m,name)
	count+=1
	m.Name=name
	m:SetAttribute("MotionFixture",true)
	m:SetAttribute("SummonMoving",true)
	m:PivotTo(CFrame.new(-450+(count%7)*17,72,math.floor(count/7)*19))
	m.Parent=folder
end
local function blank()
	local m=Instance.new("Model")
	local root=Instance.new("Part")
	root.Name="HumanoidRootPart"
	root.Anchored=true
	root.CanCollide=false
	root.Transparency=1
	root.Size=Vector3.new(5,4,5)
	root.Parent=m
	m.PrimaryPart=root
	return m,root
end
for _,key in {"RinneRhino","RinneOx","RinnePanda","RinneCrab","RinneCentipede","RinneBird","WarBird","RinneHound","SplitHound","RinneChameleon","RinneStatue"} do
	for i=1,if key=="SplitHound" then 4 else 1 do
		local kind=if key=="WarBird" then "RinneBird" elseif key=="SplitHound" then "RinneHound" else key
		local m=require(V.NagatoSummonRig).build(kind,key=="SplitHound")
		m:SetAttribute("NativeNagatoSummon",true)
		m:SetAttribute("NagatoSummonKind",kind)
		m:SetAttribute("NagatoVisualKind",key)
		place(m,key..i)
	end
end
for _,name in {"Gamakichi","Aoda"} do
	for i=1,2 do
		local m,root=blank()
		require(S[name.."Appearance"]).Build(m,root,i==2)
		m:SetAttribute("Native"..name,true)
		place(m,name..i)
	end
end
for i=0,4 do
	local m=require(V.KakashiHoundRig).new(i==0,i,i==4)
	place(m,"Hound"..i)
end
local dragon,body=blank()
require(V.MadaraAppearance).attach(V.MadaraDragon,dragon,body,CFrame.identity,1,0,"DragonJoint")
dragon:SetAttribute("DragonStrideAt",workspace:GetServerTimeNow())
dragon:AddTag("MadaraWoodDragon")
place(dragon,"Dragon")
return count
