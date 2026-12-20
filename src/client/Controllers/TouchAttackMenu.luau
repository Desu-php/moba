--!strict
-- A page in the existing hero modal. Preferences belong to the local
-- player so that a death, hero change or new round preserves them.
local player=game:GetService("Players").LocalPlayer
local Orders=require(game:GetService("ReplicatedStorage").Shared.Combat.MeleeOrders)
local View=require(script.Parent.MobaHUDView)
local Menu={}
local pos=UDim2.fromOffset
local paper=Color3.fromRGB(255,231,178)
local quiet=Color3.fromRGB(166,192,210)
local tile=Color3.fromRGB(35,52,72)
local cyan=Color3.fromRGB(124,239,226)

local function button(parent:Frame,name:string,caption:string,x:number,y:number,w:number,h:number)
	local b=Instance.new("TextButton")
	b.Name=name
	b.Text=caption
	b.Font=Enum.Font.GothamBold
	b.TextSize=14
	b.TextColor3=paper
	b.Position=pos(x,y)
	b.Size=pos(w,h)
	b.BorderSizePixel=0
	b.BackgroundColor3=tile
	View.round(b,8)
	b.Parent=parent
	return b
end

type Choice={value:string|boolean,caption:string}
local function build(stats:Frame)
	local page=View.frame(stats,"AttackSettings",UDim2.fromScale(1,1),UDim2.new())
	page.ZIndex=5
	page.Active=true
	page.BackgroundColor3=Color3.new(1,1,1)
	View.round(page,10)
	View.tint(page,Color3.fromRGB(33,47,66),View.Ink)
	local function label(name:string,caption:string,y:number,h:number,size:number)
		local t=View.label(page,name,pos(320,h),pos(16,y),size)
		t.Text=caption
		t.TextColor3=quiet
		t.TextWrapped=true
		View.fit(t,size)
		return t
	end
	local title=label("Title","Автоатака",9,35,18)
	title.Size=pos(140,35)
	title.Position=pos(106,9)
	title.TextColor3=paper
	title.Font=Enum.Font.GothamBold
	button(page,"Back","Назад",12,8,78,38).Activated:Connect(function() page.Visible=false end)
	View.frame(page,"Rule",pos(320,1),pos(16,52)).BackgroundColor3=View.Brass

	local function row(key:string,heading:string,y:number,choices:{Choice})
		label(key.."Title",heading,y,24,14).Font=Enum.Font.GothamBold
		local w=(320-8*(#choices-1))/#choices
		for i,choice in choices do
			local b=button(page,key..i,choice.caption,16+(i-1)*(w+8),y+28,w,46)
			local rim=View.rim(b,cyan,1.5)
			local function refresh()
				local current=player:GetAttribute(key)
				local on=if current==nil then i==1 else current==choice.value
				rim.Enabled=on
				b.TextColor3=if on then cyan else View.Text
				b.BackgroundColor3=if on then Color3.fromRGB(23,75,83) else tile
			end
			b.Activated:Connect(function() player:SetAttribute(key,choice.value) end)
			player:GetAttributeChangedSignal(key):Connect(refresh)
			refresh()
		end
	end
	-- The first choice is the default (MeleeSelection.DefaultPriority).
	row("MeleePriority","Какого героя атаковать первым",60,{
		{value="Closest",caption="Ближайший"},
		{value="Percent",caption="Мин. % HP"},
		{value="Health",caption="Мин. HP"},
	})
	local seconds=string.format("%.2f",Orders.ForceWindow):gsub("%.",",")
	row("MeleeForceFollow","Куда двигаться первые "..seconds.." с атаки",148,{
		{value=false,caption="По стику"},
		{value=true,caption="К цели"},
	})
	row("MeleeHeroLockOnly","Кого можно выбрать свайпом",236,{
		{value=false,caption="Любого врага"},
		{value=true,caption="Только героя"},
	})
	label("Hint","Потяните кнопку атаки к врагу и отпустите, чтобы закрепить цель. Свайп в пустое место снимет выбор.",316,54,13)
	return page
end

function Menu.mount(stats:Frame)
	-- Last empty cell of the right column, below the attack tempo.
	local open=button(stats,"AttackOptions","Автоатака",188,344,148,32)
	open.Visible=false
	View.rim(open,View.Brass,1)
	local page:Frame?=nil
	open.Activated:Connect(function()
		if not open.Visible or not stats.Visible then return end
		local view=page or build(stats)
		page=view
		view.Visible=true
	end)
	local function close()
		local view=page
		if view then view.Visible=false end
	end
	stats:GetPropertyChangedSignal("Visible"):Connect(close)
	player:GetAttributeChangedSignal("HeroId"):Connect(close)
	return function(enabled:boolean)
		open.Visible=enabled
		if not enabled then close() end
	end
end

return Menu
