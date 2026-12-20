--!strict
-- Updated with the existing HUD refresh. These are passive children of the
-- original button, so tapping a marker still opens/aims the same book.
local Controller = require(script.Parent.AbilityController)
local View = require(script.Parent.MobaHUDView)
local Layout = require(script.Parent.HUDLayout)
local Icons = require(script.Parent.HUDIcons)
local ready = Color3.fromRGB(112,241,207)
local blocked = Color3.fromRGB(118,133,156)
local cooling = Color3.fromRGB(255,148,78)

local function marker(parent: Frame, index: number)
	local disc = View.frame(parent,"Technique"..index,UDim2.new(),UDim2.new())
	disc.AnchorPoint = Vector2.new(.5,.5)
	disc.BackgroundColor3 = View.Ink
	View.round(disc)
	local rim = View.rim(disc,ready,1)
	local icon = View.frame(disc,"Icon",UDim2.new(1,-2,1,-2),UDim2.fromOffset(1,1))
	icon.BackgroundTransparency = 1
	icon:SetAttribute("RoundArt",true)
	icon:SetAttribute("Miniature",true)
	local timer = View.label(disc,"Seconds",UDim2.fromScale(1,1),UDim2.new(),12)
	timer.Font = Enum.Font.GothamBold
	timer.BackgroundColor3 = View.Ink
	timer.TextColor3 = Color3.new(1,1,1)
	timer.ZIndex = 2
	View.round(timer)
	View.fit(timer,12)
	return {disc=disc, icon=icon, rim=rim, timer=timer, hero="", id="", seconds=-1, color=ready}
end

export type Cover = {add: (string, string, string?) -> (), finish: () -> ()}
local function new(button: TextButton): Cover
	local layer = button:FindFirstChild("Book") :: Frame
	local markers: {typeof(marker(layer,1))} = {}
	local count, previous, diameter = 0, 0, 0
	local function add(hero: string, id: string, quick: string?)
		count += 1
		local item = markers[count]
		if not item then
			item = marker(layer,count)
			markers[count] = item
		end
		if item.hero ~= hero or item.id ~= id then
			item.hero, item.id = hero, id
			item.disc:SetAttribute("AbilityId",id)
			item.icon:ClearAllChildren()
			Icons.paint(item.icon,hero,id)
		end
		-- Include required quick-cast steps and real shared cooldowns, just
		-- as in the expanded branch. A resource/form restriction has no timer.
		local reason: string? = nil
		local left: number
		if quick then
			reason, left = Controller.TouchStatus(id,quick)
		else
			left = Controller.Remaining(id)
			if left <= 0 then reason = Controller.AbilityUnavailable(id) end
		end
		local seconds = math.ceil(left)
		local color = if seconds > 0 then cooling elseif reason then blocked else ready
		if item.color ~= color then
			item.color = color
			item.rim.Color = color
			item.timer.BackgroundTransparency = if seconds > 0 then .12 elseif reason then .42 else 1
		end
		if item.seconds ~= seconds then
			item.seconds = seconds
			item.timer.Text = if seconds > 0 then tostring(seconds) else ""
		end
	end
	local function finish()
		if previous ~= count or diameter ~= layer.Size.X.Offset then
			diameter = layer.Size.X.Offset
			layer:SetAttribute("Wide",count > 4)
			for i,item in markers do
				item.disc.Visible = i <= count
				if i > count then continue end
				local x,y,size = Layout.bookMarker(i,count,diameter)
				item.disc.Position = UDim2.new(.5,x,.5,y)
				item.disc.Size = UDim2.fromOffset(size,size)
			end
			previous = count
		end
		count = 0
	end
	return {add=add,finish=finish}
end

return {new=new}
