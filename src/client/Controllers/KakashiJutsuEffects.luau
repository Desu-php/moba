--!strict
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local Effects={}
local smoke=Color3.fromRGB(203,197,188)
local dirt=Color3.fromRGB(128,103,78)
local spark=Color3.fromRGB(150,220,255)
local function particle(name:string,p:Vector3,size:Vector3,color:Color3,material:Enum.Material):Part
	local v=Instance.new("Part");v.Name=name;v.Anchored=true;v.CanQuery=false;v.CanCollide=false;v.CanTouch=false;v.CastShadow=false
	v.Color=color;v.Material=material;v.Size=size;v.Position=p;v.Parent=workspace
	return v
end
local function puff(p:Vector3,earth:boolean)
	for i=1,8 do
		local a=i*2.4
		local radial=Vector3.new(math.cos(a),0,math.sin(a))
		local v=particle(if earth then "EarthClod" else "SummoningSmoke",p+radial*.5,Vector3.one*(if earth then .24+i%3*.13 else .85),if earth then dirt else smoke,if earth then Enum.Material.Slate else Enum.Material.SmoothPlastic)
		if not earth then v.Shape=Enum.PartType.Ball;v.Transparency=.32 end
		local t=.29+(i%3)*.08
		Tween:Create(v,TweenInfo.new(t,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=p+radial*(1.2+i%3*.5)+Vector3.yAxis*(if earth then .55+i%2*.4 else 1.25),Size=v.Size*(if earth then .5 else 2.6),Transparency=1}):Play()
		Debris:AddItem(v,t)
	end
end
local function flash(p:Vector3)
	for i=1,8 do
		local angle=i*2.4
		local d=Vector3.new(math.cos(angle),math.sin(angle*1.3),math.sin(angle))*1.4
		local arc=particle("Discharge",p+d*.5,Vector3.new(.08,.08,d.Magnitude),spark,Enum.Material.Neon)
		arc.CFrame=CFrame.lookAt(p+d*.5,p+d)
		Tween:Create(arc,TweenInfo.new(.18),{Transparency=1}):Play();Debris:AddItem(arc,.2)
	end
end
function Effects.play(msg:any):boolean
	local id=msg.id
	local caster=msg.character :: Model
	local ground=msg.origin-Vector3.yAxis*2.5
	if id=="KakashiDive" or id=="KakashiEmerge" then
		puff(ground,true)
		if id=="KakashiDive" then require(script.Parent.KakashiAfterimage).play(caster,ground,Vector3.yAxis,false) end
	elseif id=="KakashiClone" or id=="CloneDischarge" then
		local p=if id=="KakashiClone" then msg.origin else msg.position
		flash(p);puff(p-Vector3.yAxis*.4,false)
	elseif id=="KakashiNinken" then
		puff(ground,true)
	elseif id=="NinkenTrail" or id=="NinkenSurface" then
		local p=msg.position-Vector3.yAxis*2.5
		puff(p,true)
		if id=="NinkenSurface" then puff(p,false) end
	elseif id=="KakashiPakkun" then
		puff(caster:GetPivot():PointToWorldSpace(Vector3.new(1,-1.9,2)),false)
	elseif id=="KakashiKunai" then
		local hand=caster:FindFirstChild("RightHand")
		local a=if hand and hand:IsA("BasePart") then hand.Position else msg.origin
		local b:Vector3=msg.position
		local d=b-a
		if d.Magnitude<.02 then flash(b);return true end
		local blade=particle("LightningKunai",a,Vector3.new(.18,.11,1.23),Color3.fromRGB(103,129,151),Enum.Material.Metal)
		blade.CFrame=CFrame.lookAt(a,b)
		local base=Instance.new("Attachment");base.Position=Vector3.new(-.09,0,.49);base.Parent=blade
		local tip=Instance.new("Attachment");tip.Position=Vector3.new(.09,0,.49);tip.Parent=blade
		local trail=Instance.new("Trail");trail.Attachment0=base;trail.Attachment1=tip;trail.Lifetime=.09;trail.Color=ColorSequence.new(spark);trail.LightEmission=.85;trail.Parent=blade
		local time=math.clamp(d.Magnitude/200,.045,.17)
		Tween:Create(blade,TweenInfo.new(time,Enum.EasingStyle.Linear),{Position=b}):Play()
		task.delay(time,function() flash(b);blade:Destroy() end)
	elseif id=="KakashiSharingan" or id=="KakashiMangekyo" or id=="KakashiGenjutsu" then
		local costume=caster:FindFirstChild("HeroAppearance")
		local eye=if costume then costume:FindFirstChild("LeftSharingan") else nil
		if eye and eye:IsA("BasePart") and (id=="KakashiGenjutsu" or caster:GetAttribute("KakashiEyeActive")) then
			local glow=Instance.new("PointLight");glow.Color=Color3.fromRGB(219,35,44);glow.Range=2;glow.Brightness=1.1;glow.Parent=eye
			Tween:Create(glow,TweenInfo.new(.32),{Brightness=0}):Play();Debris:AddItem(glow,.35)
		end
	else return false end
	return true
end
return Effects
