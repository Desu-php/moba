--!strict
-- One short pulse on each active iris. Share the light budget between eyes.
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
return function(iris:BasePart,brightness:number)
 if iris.Transparency>=1 or iris.LocalTransparencyModifier>=1 then return end
 local previous=iris:FindFirstChild("SharinganFlash")
 if previous then previous:Destroy() end
 local glow=Instance.new("PointLight")
 glow.Name="SharinganFlash"
 glow.Color=Color3.fromRGB(219,35,44)
 glow.Range=2
 glow.Brightness=brightness
 glow.Parent=iris
 Tween:Create(glow,TweenInfo.new(.32),{Brightness=0}):Play()
 Debris:AddItem(glow,.35)
end
