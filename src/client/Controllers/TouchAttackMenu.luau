--!strict
local I18n = require(script.Parent.Parent.Localization)
-- A page in the existing hero modal. Preferences belong to the local
-- player so that a death, hero change or new round preserves them.
local player=game:GetService("Players").LocalPlayer
local Settings=require(script.Parent.AccountSettings)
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
	I18n.set(b, caption)
	b.Font=Enum.Font.GothamBold
	b.TextSize=14
	b.TextScaled=true
	Instance.new("UITextSizeConstraint",b).MaxTextSize=14
	b.TextColor3=paper
	b.Position=pos(x,y)
	b.Size=pos(w,h)
	b.BorderSizePixel=0
	b.BackgroundColor3=tile
	View.round(b,8)
	b.Parent=parent
	return b
end

type Choice={value:string|boolean|number,caption:string}
local function build(stats:Frame)
	local page=View.frame(stats,"AttackSettings",UDim2.fromScale(1,1),UDim2.new())
	page.ZIndex=5
	page.Active=true
	page.BackgroundColor3=Color3.new(1,1,1)
	View.round(page,10)
	View.tint(page,Color3.fromRGB(33,47,66),View.Ink)
	local function tab(name:string,caption:string,x:number)
		local switch=button(page,name,caption,x,8,116,38)
		local rim=View.rim(switch,cyan,1.5)
		local content=View.frame(page,name.."Options",UDim2.fromScale(1,1),UDim2.new())
		content.BackgroundTransparency=1
		return {switch=switch,rim=rim,content=content}
	end
	local combat=tab("Combat","Автоатака",100)
	local controls=tab("Controls","Кнопки",224)
	local function selectTab(current:Frame)
		for _,item in {combat,controls} do
			local on=current==item.content
			item.content.Visible=on
			item.rim.Enabled=on
			item.switch.TextColor3=if on then cyan else paper
		end
	end
	combat.switch.Activated:Connect(function() selectTab(combat.content) end)
	controls.switch.Activated:Connect(function() selectTab(controls.content) end)
	selectTab(combat.content)
	button(page,"Back","Назад",12,8,78,38).Activated:Connect(function() page.Visible=false end)
	View.frame(page,"Rule",pos(320,1),pos(16,52)).BackgroundColor3=View.Brass

	local function label(parent:Frame,name:string,caption:string,y:number,h:number,size:number)
		local t=View.label(parent,name,pos(320,h),pos(16,y),size)
		I18n.set(t, caption)
		t.TextColor3=quiet
		t.TextWrapped=true
		View.fit(t,size)
		return t
	end
	local function row(parent:Frame,key:string,heading:string,y:number,choices:{Choice},default:number?)
		label(parent,key.."Title",heading,y,24,14).Font=Enum.Font.GothamBold
		local w=(320-8*(#choices-1))/#choices
		for i,choice in choices do
			local b=button(parent,key..i,choice.caption,16+(i-1)*(w+8),y+25,w,46)
			local rim=View.rim(b,cyan,1.5)
			local function refresh()
				local current=player:GetAttribute(key)
				local on=if current==nil then i==(default or 1) else current==choice.value
				rim.Enabled=on
				b.TextColor3=if on then cyan else View.Text
				b.BackgroundColor3=if on then Color3.fromRGB(23,75,83) else tile
			end
			b.Activated:Connect(function()
				if key=="MeleeAutoApproach" and choice.value==false then
					Settings.set("MeleeForceFollow",false)
				end
				Settings.set(key,choice.value)
			end)
			player:GetAttributeChangedSignal(key):Connect(refresh)
			refresh()
		end
	end
	row(combat.content,"MeleePriority","Какого героя атаковать первым",58,{
		{value="Closest",caption="Ближайший"},
		{value="Percent",caption="Мин. % HP"},
		{value="Health",caption="Мин. HP"},
	})
	row(combat.content,"MeleeHeroLockOnly","Кого можно выбрать свайпом",137,{
		{value=false,caption="Любого врага"},
		{value=true,caption="Только героя"},
	})
	row(combat.content,"MeleeAutoApproach","Сближаться с целью автоматически",216,{
		{value=true,caption="Да"},
		{value=false,caption="Нет"},
	})
	local follow=View.frame(combat.content,"Follow",pos(352,76),pos(0,295))
	follow.BackgroundTransparency=1
	local seconds=string.format("%.2f",Orders.ForceWindow):gsub("%.",",")
	row(follow,"MeleeForceFollow","Куда двигаться первые "..seconds.." с атаки",0,{
		{value=false,caption="По стику"},
		{value=true,caption="К цели"},
	})
	local manual=label(combat.content,"Manual","Подведите героя стиком на расстояние удара. Кнопка атаки больше не ведёт к цели.",300,62,14)
	local function refreshApproach()
		follow.Visible=player:GetAttribute("MeleeAutoApproach")~=false
		manual.Visible=not follow.Visible
	end
	player:GetAttributeChangedSignal("MeleeAutoApproach"):Connect(refreshApproach)
	refreshApproach()

	row(controls.content,"MeleeButtonSize","Размер кнопок атаки",60,{
		{value="Small",caption="Меньше"},
		{value="Standard",caption="Обычный"},
		{value="Large",caption="Больше"},
	},2)
	row(controls.content,"MeleeButtonHeight","Положение кнопки с кунаем",148,{
		{value="Low",caption="Ниже"},
		{value="Middle",caption="По центру"},
		{value="High",caption="Выше"},
	},2)
	row(controls.content,"MeleeSwipeScale","Чувствительность свайпа",236,{
		{value=1.25,caption="Низкая"},
		{value=1,caption="Обычная"},
		{value=.75,caption="Высокая"},
	},2)
	label(controls.content,"Hint","Потяните кунай к врагу и отпустите, чтобы закрепить цель. Свайп в пустое место снимет выбор.",315,56,13)
	return page
end

function Menu.mount(stats:Frame)
	-- Both desktop and touch share CharacterStats. Keep the language picker
	-- inside that modal so a tap cannot also issue a combat order.
	local language=button(stats,"Language","Язык",16,332,149,44)
	View.rim(language,View.Brass,1)
	language.Activated:Connect(function()
		if stats.Visible then Settings.language() end
	end)
	local open=button(stats,"AttackOptions","Автоатака",188,332,148,44)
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
