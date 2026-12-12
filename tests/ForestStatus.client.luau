-- Studio-only fixture. Run alongside ForestSolo in a disposable Play session.
assert(game:GetService("RunService"):IsStudio())
local player=game.Players.LocalPlayer
local gui=player:WaitForChild("PlayerGui")
local panel=gui:WaitForChild("AbilityHUD",30):WaitForChild("Abilities",10)
local stack=panel:WaitForChild("ForestStatus",20)
local limit=os.clock()+75
repeat
	task.wait(.2)
	assert(os.clock()<limit,"ForestSolo did not finish both scrolls")
until player.Character and player.Character:GetAttribute("BrushHidden") and stack.Scroll2.Visible
task.wait(.4)
assert(not gui:FindFirstChild("ForestStatus"),"old top banner is still present")
local viewport=workspace.CurrentCamera.ViewportSize
local count=0
for _,row in stack:GetChildren() do
	if not row:IsA("Frame") then continue end
	assert(row.Visible and stack.Visible,row.Name)
	local pos,size=row.AbsolutePosition,row.AbsoluteSize
	assert(pos.X>=panel.AbsolutePosition.X+panel.AbsoluteSize.X and pos.X+size.X<=viewport.X+1,row.Name)
	assert(pos.Y>=viewport.Y*.65 and pos.Y+size.Y<=viewport.Y+1,row.Name)
	assert(row.Title.TextFits and row.Remaining.TextFits,row.Name.." cropped")
	if row.Name~="Brush" then
		assert(row.Remaining.Text~="" and row.Time.Size.X.Scale>0,row.Name.." missing duration")
	end
	count+=1
end
assert(count==7)
print("[ForestQA] bottom effects",count,viewport,stack.AbsolutePosition,stack.AbsoluteSize)
local m=player.Character
local previous=m:GetAttribute("SpiritUntil")
m:SetAttribute("SpiritUntil",workspace:GetServerTimeNow()-.1)
task.wait(.4)
assert(not stack.Spirit.Visible and stack.Vitality.Visible,"independent expiry")
m:SetAttribute("SpiritUntil",previous)
print("[ForestQA] HUD PASS")
