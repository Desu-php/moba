--!strict
local I18n = require(script.Parent.Parent.Localization)
-- A second page of CharacterStats. The stats modal already suspends combat
-- input, including when the user leaves a finger on the movement stick.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local View = require(script.Parent.MobaHUDView)
local Icons = require(script.Parent.HUDIcons)
local Editor = {}

type Entry = {id:string, name:string, level:number?}
export type Book = {group:number, title:string, primary:string, entries:{Entry}}
export type Data = {hero:string, books:{Book}, favorites:{string}, favoriteHints:{[number]:string}}
type Assign = (group:number, id:string, slot:number) -> ()

local cyan = Color3.fromRGB(112,241,228)
local paper = Color3.fromRGB(255,231,178)
local quiet = Color3.fromRGB(159,184,202)
local line = Color3.fromRGB(73,92,115)
local tile = Color3.fromRGB(30,45,64)
local pos = UDim2.fromOffset

local function label(parent:Instance,name:string,x:number,y:number,w:number,h:number,size:number,color:Color3)
	local t = View.label(parent,name,pos(w,h),pos(x,y),size)
	t.Font = Enum.Font.GothamBold
	t.TextColor3 = color
	View.fit(t,size)
	return t
end

local function button(parent:Instance,name:string,x:number,y:number,w:number,h:number,caption:string)
	local b = Instance.new("TextButton")
	b.Name = name
	I18n.set(b, caption)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	if caption~="" and name~="Previous" and name~="Next" then
		b.TextScaled=true
		Instance.new("UITextSizeConstraint",b).MaxTextSize=14
	end
	b.TextColor3 = paper
	b.Position = pos(x,y)
	b.Size = pos(w,h)
	b.BorderSizePixel = 0
	b.BackgroundColor3 = tile
	View.round(b,8)
	b.Parent = parent
	return b
end

local function symbol(b:TextButton,x:number,y:number,size:number)
	local f = View.frame(b,"Symbol",pos(size,size),pos(x,y))
	f.BackgroundTransparency = 1
	f:SetAttribute("RoundArt",true)
end

local function makeChoice(parent:Frame,index:number)
	local b = button(parent,"Choice"..index,0,0,54,54,"")
	b.BackgroundTransparency = 1
	local disc = View.frame(b,"Disc",pos(50,50),pos(2,2))
	disc.BackgroundColor3 = View.Ink
	View.round(disc)
	local rim = View.rim(disc,View.Brass,1.5)
	symbol(b,4,4,46)
	local lock = label(b,"Locked",3,3,48,48,14,paper)
	lock.BackgroundColor3 = View.Ink
	lock.BackgroundTransparency = .36
	lock.ZIndex = 2
	View.round(lock)
	return {button=b,rim=rim,lock=lock}
end

local function makeSlot(parent:Frame,index:number)
	local name = if index==0 then "Primary" else "Favorite"..index
	local b = button(parent,name,16+index*109,281,102,85,"")
	local rim = View.rim(b,line,1)
	local disc = View.frame(b,"Disc",pos(46,46),pos(28,8))
	disc.BackgroundColor3 = View.Ink
	View.round(disc)
	View.rim(disc,View.Brass,1)
	label(disc,"Empty",0,0,46,46,24,quiet).Text = "+"
	symbol(b,29,9,44)
	local lock = label(b,"Locked",29,9,44,44,13,paper)
	lock.BackgroundColor3 = View.Ink
	lock.BackgroundTransparency = .32
	View.round(lock)
	local t = label(b,"Caption",3,57,96,21,13,paper)
	I18n.set(t, if index==0 then "Основная" else "Избранное "..index)
	return {button=b,rim=rim,caption=t,lock=lock}
end

local function build(stats:Frame,assign:Assign,reset:()->(),refresh:()->())
	local panel = View.frame(stats,"BookEditor",UDim2.fromScale(1,1),UDim2.new())
	panel.ZIndex = 5
	panel.Active = true
	panel.BackgroundColor3 = Color3.new(1,1,1)
	View.round(panel,10)
	View.tint(panel,Color3.fromRGB(33,47,66),View.Ink)
	local back = button(panel,"Back",12,4,78,42,"Назад")
	I18n.set(label(panel,"Heading",94,8,154,36,17,paper), "Техники")
	local defaults = button(panel,"Reset",252,4,88,42,"Сбросить")
	defaults.TextColor3 = quiet
	View.frame(panel,"Rule",pos(320,1),pos(16,50)).BackgroundColor3 = line
	local prev = button(panel,"Previous",16,57,48,42,"‹")
	local nextBook = button(panel,"Next",288,57,48,42,"›")
	prev.TextSize,nextBook.TextSize = 30,30
	local title = label(panel,"BookTitle",69,56,214,24,17,paper)
	local page = label(panel,"Page",69,80,214,17,12,quiet)
	local selectedName = label(panel,"Selection",14,231,324,24,17,cyan)
	local prompt = label(panel,"Prompt",14,256,324,18,13,quiet)

	local books:{Book} = {}
	local index = 1
	local selected:Entry? = nil
	local choices:{typeof(makeChoice(panel,1))} = {}
	local slots:{typeof(makeSlot(panel,0))} = {}
	local function show(data:Data)
		local previous = books[index]
		books = data.books
		index = 1
		if previous then
			for i,book in books do
				if book.group==previous.group then index=i; break end
			end
		end
		local book = books[index]
		if #book.entries==0 then panel.Visible=false; return end
		I18n.set(title, book.title)
		page.Text = string.format("%d / %d",index,#books)
		prev.Visible = #books>1
		nextBook.Visible = prev.Visible
		local wanted = if selected then selected.id else book.primary
		local found:Entry? = nil
		for _,entry in book.entries do
			if entry.id==wanted then found=entry; break end
		end
		local choice = found or book.entries[1]
		selected = choice
		local locked = choice.level~=nil
		I18n.set(selectedName, choice.name)
		selectedName.TextColor3 = if locked then quiet else cyan
		I18n.set(prompt, if locked then "Откроется на уровне "..tostring(choice.level) else "Выберите слот для этой техники")

		local count = #book.entries
		local columns = if count<=5 then count else math.ceil(count/2)
		for i,entry in book.entries do
			local cell = choices[i]
			if not cell then
				cell = makeChoice(panel,i)
				choices[i] = cell
				cell.button.Activated:Connect(function()
					local active = books[index]
					if not active or not panel.Visible then return end
					selected = active.entries[i]
					refresh()
				end)
			end
			local row = if i<=columns then 0 else 1
			local width = if row==0 then columns else count-columns
			local col = (i-1)%columns
			cell.button.Position = pos(149+(col-(width-1)/2)*64,if count<=5 then 139 else 109+row*62)
			cell.button.Visible = true
			Icons.update(cell.button,data.hero,entry.id)
			cell.lock.Visible = entry.level~=nil
			I18n.set(cell.lock, if entry.level then "Ур. "..entry.level else "")
			local chosen = entry==choice and not locked
			cell.rim.Color = if chosen then cyan elseif entry.level then line else View.Brass
			cell.rim.Thickness = if chosen then 3 else 1.5
		end
		for i=count+1,#choices do choices[i].button.Visible=false end
		for slot,cell in slots do
			local id = if slot==0 then book.primary else data.favorites[slot] or ""
			local equipped = id==choice.id and not locked
			cell.rim.Color = if equipped then cyan else line
			cell.rim.Thickness = if equipped then 2 else 1
			cell.caption.TextColor3 = if equipped then cyan elseif locked then quiet else paper
			cell.button.AutoButtonColor = not locked
			local icon = cell.button:FindFirstChild("Symbol") :: Frame
			icon.Visible = id~=""
			cell.lock.Visible = data.favoriteHints[slot]~=nil
			I18n.set(cell.lock, data.favoriteHints[slot] or "")
			if id~="" then Icons.update(cell.button,data.hero,id) end
		end
	end
	local function turn(direction:number)
		if #books<2 then return end
		index = (index-1+direction)%#books+1
		selected = nil
		refresh()
	end
	prev.Activated:Connect(function() turn(-1) end)
	nextBook.Activated:Connect(function() turn(1) end)
	back.Activated:Connect(function() panel.Visible=false end)
	defaults.Activated:Connect(function()
		reset()
		selected=nil
		refresh()
	end)
	for i=0,2 do
		local slot = makeSlot(panel,i)
		slots[i] = slot
		slot.button.Activated:Connect(function()
			local active,choice = books[index],selected
			if not active or not choice or choice.level or not panel.Visible then return end
			assign(active.group,choice.id,i)
			refresh()
		end)
	end
	return {panel=panel,render=show}
end

function Editor.mount(stats:Frame,get:()->Data?,assign:Assign,reset:()->())
	local title = stats:FindFirstChild("Title") :: TextLabel
	local full = title.Size
	local open = button(stats,"Techniques",204,3,96,40,"Техники")
	open.Visible = false
	open.ZIndex = 3
	View.rim(open,View.Brass,1)
	local page:typeof(build(stats,assign,reset,function() end))? = nil
	local function refresh()
		local data = if stats.Visible then get() else nil
		open.Visible = data~=nil and #data.books>0
		title.Size = if open.Visible then pos(182,24) else full
		local ui = page
		if not ui or not ui.panel.Visible then return end
		if data and #data.books>0 then ui.render(data) else ui.panel.Visible=false end
	end
	open.Activated:Connect(function()
		if not open.Visible or not stats.Visible then return end
		local ui = page or build(stats,assign,reset,refresh)
		page = ui
		ui.panel.Visible = true
		refresh()
	end)
	local player = Players.LocalPlayer
	stats:GetPropertyChangedSignal("Visible"):Connect(refresh)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	player:GetAttributeChangedSignal("HeroId"):Connect(function()
		local ui = page
		if ui then ui.panel.Visible=false end
		refresh()
	end)
	refresh()
	return refresh
end

return Editor
