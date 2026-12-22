--!strict
-- One palette and one template set per faction/role, shared by every wave.
local Library = require(script.Parent.CostumeLibrary)
local Views = require(script.Parent.NpcViews)
local Media = script.Parent:WaitForChild("MinionMedia")
local Appearance = {}
type Bank = {pieces: Library.Templates, offsets: {[string]:CFrame}, ready: boolean}
local banks: {[string]:Bank} = {}

local function request(key: string): Bank
	if banks[key] then return banks[key] end
	local bank: Bank = {pieces={}, offsets={}, ready=false}
	banks[key] = bank
	task.defer(function()
		local source = Media:FindFirstChild(key)
		if not source then return end
		local ok, reason = pcall(Library.load, source, bank.pieces, bank.offsets)
		if ok then
			bank.ready = true
		else
			for _,part in bank.pieces do part:Destroy() end
			table.clear(bank.pieces)
			warn("[Minions] Using simple costume for", key, reason)
		end
	end)
	return bank
end

local hex = Color3.fromHex
local cloth, dark, skin, vest = hex("313D51"), hex("242C3C"), hex("D9A982"), hex("586A50")
local pale, shade, leaf, bud = hex("DAE2CC"), hex("C0CDB6"), hex("3E5E4B"), hex("BD9049")
local steel, wraps = hex("9BA9BB"), hex("BBC2B3")
local function tint(rig: Model, organic: boolean)
	for _,part in rig:GetChildren() do
		if not part:IsA("BasePart") or part == rig.PrimaryPart then continue end
		local name = part.Name
		if organic then
			part.Color = if name=="Head" or name:find("Upper") then pale else shade
		else
			part.Color = if name=="Head" then skin elseif name=="UpperTorso" then vest
				elseif name:find("Hand") or name:find("Foot") then dark else cloth
		end
	end
end

local function simple(rig: Model, folder: Folder, organic: boolean, ranged: boolean)
	local size, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local function add(body: string, name: string, dims: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name, part.Shape = name, shape or Enum.PartType.Block
		part.Color, part.Size = color, dims
		part.Material = Enum.Material.SmoothPlastic
		Library.mount(part,rig:FindFirstChild(body) :: BasePart,offset,folder,nil)
	end
	for _,side in {-1,1} do
		local arm = if side==1 then "RightLowerArm" else "LeftLowerArm"
		add("Head","Eye",size(.24,.08,.075),dark,cf(.24*side,0,-.59)*rot(0,-side*.26,side*.18))
		if organic then
			add("UpperTorso","Leaf",size(.44,1.54,.77),leaf,cf(.96*side,.6,.38)*rot(.32,0,-side*.31),Enum.PartType.Wedge)
			add("Head","Sprout",size(.58,.54,1.03),shade,cf(.31*side,.52,0)*rot(.25,0,-side*.18),Enum.PartType.Wedge)
			if ranged then
				add("UpperTorso","Bud",size(.79,1.47,.89),bud,cf(.5*side,.47,.73)*rot(.2,0,-side*.34),Enum.PartType.Wedge)
			else
				add(arm,"Spur",size(.3,.41,1.74),leaf,cf(.36*side,-.32,-.52)*rot(-.84,0,0),Enum.PartType.Wedge)
			end
		else
			add("UpperTorso","Pocket",size(.64,.67,.23),hex("75815D"),cf(side*.52,-.1,-.55))
			add(arm,"Wrap",size(1.025,.37,1.025),wraps,cf(0,-.15,0))
		end
	end
	if not organic then
		add("Head","Hair",size(1.39,.46,1.32),if ranged then hex("604739") else dark,cf(0,.56,0)*rot(.1,0,.11))
		add("Head","Headband",size(1.32,.27,1.31),cloth,cf(0,.26,0))
		add("Head","Plate",size(.82,.25,.055),steel,cf(0,.26,-.68))
		add("Head","Mask",size(.56,1.29,1.29),dark,cf(0,-.35,0)*rot(0,0,math.pi/2),Enum.PartType.Cylinder)
		add("UpperTorso","Collar",size(1.74,.35,1.18),vest,cf(0,.71,0))
		if ranged then
			local scroll = cf(0,.32,.91)*rot(0,0,.35)
			add("UpperTorso","Scroll",size(2.52,.79,.79),hex("8C4D36"),scroll,Enum.PartType.Cylinder)
			add("UpperTorso","Paper",size(2.03,.83,.83),hex("CCB888"),scroll,Enum.PartType.Cylinder)
		end
	end
	if ranged or not organic then
		add("RightHand","Grip",size(.95,.18,.18),if organic then leaf else dark,rot(0,math.pi/2,0),Enum.PartType.Cylinder)
		for _,side in {-1,1} do
			add("RightHand","Point",size(.15,.24,1.14),if organic then leaf else steel,
				cf(.12*side,0,-.98)*rot(0,0,-side*math.pi/2),Enum.PartType.Wedge)
		end
	end
end

local function dress(rig: Model, bank: Bank, organic: boolean, ranged: boolean)
	local old = rig:FindFirstChild("MinionCosmetics")
	local folder = Instance.new("Folder")
	folder.Name = "MinionCosmetics"
	if bank.ready then
		for body,piece in bank.pieces do
			Library.mount(piece:Clone(),rig:FindFirstChild(body) :: BasePart,bank.offsets[body],folder,nil)
		end
		folder:SetAttribute("Detailed",true)
	else
		simple(rig,folder,organic,ranged)
	end
	if old then old:Destroy() end
	folder.Parent = rig
end

function Appearance.apply(model: Model, key: string, frame: CFrame, organic: boolean, ranged: boolean): Model?
	local rig = Views.lane(model,key,frame)
	if not rig then return nil end
	local bank = request(key)
	local clothes = rig:FindFirstChild("MinionCosmetics")
	if not clothes then tint(rig,organic) end
	if not clothes or (bank.ready and not clothes:GetAttribute("Detailed")) then
		dress(rig,bank,organic,ranged)
	end
	return rig
end

function Appearance.upgrade(rig: Model, organic: boolean, ranged: boolean): boolean
	local bank = banks[rig.Name]
	if not bank.ready then return false end
	dress(rig,bank,organic,ranged)
	return true
end

function Appearance.weapon(rig: Model, hidden: boolean)
	local folder = rig:FindFirstChild("MinionCosmetics") :: Folder
	for _,piece in folder:GetChildren() do
		if piece:IsA("BasePart") and piece:GetAttribute("CosmeticBody")=="RightHand" then
			piece.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

return table.freeze(Appearance)
