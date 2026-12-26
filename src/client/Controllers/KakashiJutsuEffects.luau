--!strict
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Effects={}
local Flash=require(script.Parent.SharinganFlash)
local Lightning=require(script.Parent.Fx.Lightning)
local Dust=require(script.Parent.Fx.Dust)
local Chakra=require(script.Parent.Fx.Chakra)
local function particle(name:string,p:Vector3,size:Vector3,color:Color3,material:Enum.Material):Part
	local v=Instance.new("Part");v.Name=name;v.Anchored=true;v.CanQuery=false;v.CanCollide=false;v.CanTouch=false;v.CastShadow=false
	v.Color=color;v.Material=material;v.Size=size;v.Position=p;v.Parent=workspace
	return v
end
-- Every effect gets its own owner, removed once it can no longer be playing.
local function owner(name:string,seconds:number):Folder
	local folder=Instance.new("Folder");folder.Name=name;folder.Parent=workspace
	Debris:AddItem(folder,seconds)
	return folder
end
local function dust(p:Vector3,radius:number,earth:boolean,at:number)
	Dust.puff(owner("DustEffect",1.2),p,radius,at,earth)
end
function Effects.play(msg:any):boolean
	local id=msg.id
	local caster=msg.character :: Model
	local ground=msg.origin-Vector3.yAxis*2.5
	local now=msg.at or workspace:GetServerTimeNow()
	if id=="KakashiDive" or id=="KakashiEmerge" then
		dust(ground,if id=="KakashiEmerge" then 4.5 else 3.5,true,now+(if id=="KakashiDive" then .2 else 0))
		if id=="KakashiDive" then require(script.Parent.KakashiAfterimage).play(caster,ground,Vector3.yAxis,false) end
	elseif id=="KakashiClone" or id=="CloneDischarge" then
		local p=if id=="KakashiClone" then msg.origin else msg.position
		-- The discharge of a struck clone reaches further than the split itself.
		Lightning.burst(owner(id.."Effect",1.5),p,if id=="KakashiClone" then 1 else 1.5,now)
		dust(p-Vector3.yAxis*2.5,3,false,now)
	elseif id=="KakashiNinken" then
		dust(ground,4,true,now+.34)
	elseif id=="NinkenTrail" or id=="NinkenSurface" then
		local p=msg.position-Vector3.yAxis*2.5
		dust(p,if id=="NinkenSurface" then 4.5 else 2,true,now)
	elseif id=="KakashiPakkun" then
		dust(caster:GetPivot():PointToWorldSpace(Vector3.new(1,-2.6,2)),2.4,false,now+.28)
	elseif id=="KakashiKunai" then
		local hand=caster:FindFirstChild("RightHand")
		local a=if hand and hand:IsA("BasePart") then hand.Position else msg.origin
		local b:Vector3=msg.position
		local d=b-a
		if d.Magnitude<.02 then Lightning.burst(owner("KunaiEffect",1.2),b,.7,now);return true end
		local blade=particle("LightningKunai",a,Vector3.new(.18,.11,1.23),Color3.fromRGB(103,129,151),Enum.Material.Metal)
		blade.CFrame=CFrame.lookAt(a,b)
		local time=math.clamp(d.Magnitude/200,.045,.17)
		Tween:Create(blade,TweenInfo.new(time,Enum.EasingStyle.Linear),{Position=b}):Play()
		local folder=owner("KunaiEffect",1.5)
		Lightning.streak(folder,a,b,now,time)
		task.delay(time,function() Lightning.burst(folder,b,.7,now+time);blade:Destroy() end)
	elseif id=="KakashiSharingan" or id=="KakashiMangekyo" or id=="KakashiGenjutsu" then
		local costume=caster:FindFirstChild("HeroAppearance")
		local eye=if costume then costume:FindFirstChild("LeftSharingan") else nil
		if eye and eye:IsA("BasePart") and (id=="KakashiGenjutsu" or caster:GetAttribute("KakashiEyeActive")) then
			Flash(eye,1.1)
		end
		local red=Color3.fromRGB(236,54,62)
		local folder=owner(id.."Effect",3)
		Chakra.pulse(folder,function():CFrame?
			local head=caster:FindFirstChild("Head")
			if not head or not head:IsA("BasePart") then return nil end
			return head.CFrame*CFrame.new(-.25,.09,-.7)
		end,red,now+.18)
		local victim=msg.victim :: Model?
		if id=="KakashiGenjutsu" and victim then
			Chakra.swirl(folder,function():Vector3?
				local head=victim:FindFirstChild("Head")
				return if head and head:IsA("BasePart") then head.Position+Vector3.yAxis*1.3 else nil
			end,red,2.2,now+.25,1.6,false)
		end
	else return false end
	return true
end
return Effects
