--!strict
local Store = require(script.Parent.StoreHeroAppearance)
local template = script.Parent:WaitForChild("MadaraStoreRig") :: Model
local Appearance={}
function Appearance.attach(templateFolder:Instance,container:Instance,body:BasePart,offset:CFrame,scale:number,alpha:number,jointName:string?)
	for _,original in templateFolder:GetChildren() do
		if not original:IsA("BasePart") then continue end
		local part=original:Clone()
		part:AddTag("MadaraStormProp")
		part.Size*=scale
		local mount=offset*CFrame.new(original.Position*scale)*original.CFrame.Rotation
		part.CFrame=body.CFrame*mount
		part.Transparency=1
		part:SetAttribute("PropTransparency",alpha)
		part:SetAttribute("HeroCosmetic",true)
		if jointName then
			local joint=Instance.new("Motor6D")
			joint.Name=jointName
			joint.Part0,joint.Part1,joint.C0=body,part,mount
			joint.Parent=part
		else
			local weld=Instance.new("WeldConstraint")
			weld.Part0,weld.Part1=body,part
			weld.Parent=part
		end
		part.Parent=container
	end
end
function Appearance.Apply(model: Model)
	Store.apply(model, template, "Madara", "Madara-R15-3475967800-1")
	model:SetAttribute("HeroVisualForm", "Madara")
end
return Appearance
