--!strict
local View = require(script.Parent.MobaHUDView)
local Layout = require(script.Parent.TouchLayout)
local Skills = require(script.Parent.TouchSkills)
local CombatInput = require(script.Parent.InputController)
local AttackMenu = require(script.Parent.TouchAttackMenu)
local Items = require(game:GetService("ReplicatedStorage").Shared.Config.ItemConfig)
local player = game:GetService("Players").LocalPlayer
local TouchHUD = {}

local function pressFeedback(b:GuiObject,mode:string,color:Color3,dim:Frame?)
	local thickness=if dim then 1.5 else 2
	local rim=View.rim(b,color,thickness)
	local function refresh()
		local down=player:GetAttribute("MeleeButton")==mode
		rim.Color=if down then Color3.new(1,1,1) else color
		rim.Thickness=if down then 3 else thickness
		rim.Transparency=if dim and dim.Visible then .65 else 0
	end
	player:GetAttributeChangedSignal("MeleeButton"):Connect(refresh)
	if dim then dim:GetPropertyChangedSignal("Visible"):Connect(refresh) end
	refresh()
end

local function attackButton(parent:Frame):TextButton
	local b=Instance.new("TextButton")
	b.Name="Attack"
	b.Text=""
	b.AnchorPoint=Vector2.new(.5,.5)
	b.Size=UDim2.fromOffset(Layout.AttackSize,Layout.AttackSize)
	b.BackgroundColor3=View.Ink
	b.BackgroundTransparency=.12
	b.Visible=false
	View.round(b)
	pressFeedback(b,"Main",View.Brass)
	b.Parent=parent
	local disc=View.frame(b,"Lacquer",UDim2.fromOffset(72,72),UDim2.fromOffset(5,5))
	disc.BackgroundColor3=Color3.new(1,1,1)
	View.round(disc)
	View.rim(disc,View.Ember,1.5)
	View.tint(disc,Color3.fromRGB(176,71,35),Color3.fromRGB(64,27,29))
	local weapon=View.frame(disc,"Kunai",UDim2.fromScale(1,1),UDim2.new())
	weapon.BackgroundTransparency=1
	weapon.Rotation=41
	local function part(x:number,y:number,w:number,h:number,color:Color3):Frame
		local p=View.frame(weapon,"Detail",UDim2.fromOffset(w,h),UDim2.fromOffset(x,y))
		p.AnchorPoint=Vector2.new(.5,.5)
		p.BackgroundColor3=color
		return p
	end
	local white=Color3.fromRGB(255,240,198)
	part(36,22,18,18,white).Rotation=45
	part(36,31,14,19,white)
	part(39,30,6,21,View.Brass)
	part(36,40,27,4,View.Ink)
	part(36,41,25,2,white)
	part(36,50,7,15,View.Ink)
	for y=45,55,4 do part(36,y,7,2,View.Brass).Rotation=-18 end
	local ring=part(36,61,8,8,View.Ink)
	View.round(ring)
	View.rim(ring,white,2)
	b.InputBegan:Connect(function(input)
		if not Skills.busy() then CombatInput.BeginTouchAttack(input,b) end
	end)
	return b
end

-- Reserve a full-size tap target around the smaller painted medallion.
local function focusButton(parent:Frame,mode:"Farm"|"Siege")
	local farm=mode=="Farm"
	local b=Instance.new("TextButton")
	b.Name=mode
	b.Text=""
	b.AnchorPoint=Vector2.new(.5,.5)
	b.Size=UDim2.fromOffset(Layout.Size,Layout.Size)
	b.BackgroundTransparency=1
	b.Visible=false
	b.Parent=parent
	local inset=(Layout.Size-Layout.DiscSize)/2
	local disc=View.frame(b,"Seal",UDim2.fromOffset(Layout.DiscSize,Layout.DiscSize),UDim2.fromOffset(inset,inset))
	View.round(disc)
	disc.BackgroundColor3=Color3.new(1,1,1)
	View.tint(disc,if farm then Color3.fromRGB(30,100,121) else Color3.fromRGB(130,70,42),View.Ink)
	local pale=if farm then Color3.fromRGB(181,251,245) else Color3.fromRGB(255,228,163)
	local function mark(x:number,y:number,w:number,h:number,color:Color3,rotation:number?):Frame
		local f=View.frame(disc,"Detail",UDim2.fromOffset(w,h),UDim2.fromOffset(x,y))
		f.AnchorPoint=Vector2.new(.5,.5)
		f.Rotation=rotation or 0
		f.BackgroundColor3=color
		return f
	end
	if farm then
		-- Masked minion with a forehead protector and tied band.
		mark(35,16,10,4,pale,-35)
		mark(35,21,9,3,pale,14)
		View.round(mark(22,23,24,26,pale),10)
		View.round(mark(22,23,20,22,View.Ink),8)
		View.round(mark(22,16,24,7,pale),2)
		mark(22,16,4,4,View.Ink,45)
		for sign=-1,1,2 do
			mark(22+sign*5,24,7,3,pale,-sign*14)
			mark(22+sign*5,33,12,4,pale,-sign*27)
		end
	else
		-- Watchtower, with flared eaves, an open gate and a pennant.
		mark(23,11,2,9,pale)
		mark(27,9,8,4,View.Ember)
		for sign=-1,1,2 do
			mark(23+sign*6,17,16,4,pale,sign*25)
			mark(23+sign*7,28,4,16,pale,-sign*5)
		end
		mark(23,21,30,3,pale)
		mark(23,25,15,5,pale)
		mark(23,36,24,3,pale)
	end
	local dim=View.frame(b,"Dim",disc.Size,disc.Position)
	View.round(dim)
	dim.BackgroundColor3=View.Ink
	dim.BackgroundTransparency=.33
	dim.Visible=false
	local ring=View.frame(b,"Ring",disc.Size,disc.Position)
	ring.BackgroundTransparency=1
	View.round(ring)
	pressFeedback(ring,mode,pale,dim)
	b.InputBegan:Connect(function(input)
		if not dim.Visible and not Skills.busy() then CombatInput.BeginTouchAttack(input,b,mode) end
	end)
	return b,dim
end

-- Keep the existing stats and shop actions. Their tap areas span the full
-- height of this strip, even though the visible KDA background is thinner.
local function matchInfo(screen:ScreenGui,panel:Frame,toggle:GuiObject,gold:TextLabel)
	local strip=View.frame(screen,"MatchInfo",UDim2.new(),UDim2.new(1,-5,0,2))
	strip.AnchorPoint=Vector2.new(1,0)
	strip.BackgroundTransparency=1
	strip.Visible=false
	local counters=View.frame(toggle,"KDA",UDim2.new(1,0,0,25),UDim2.fromOffset(0,2))
	counters.BackgroundColor3=View.Ink
	counters.BackgroundTransparency=.22
	counters.Visible=false
	View.round(counters,6)
	local labels:{TextLabel}={}
	for i,name in {"TotalKills","TotalDeaths","Assists"} do
		local offset=(i-1)/3
		local value=View.label(counters,name,UDim2.new(1/3,-17,1,0),UDim2.new(offset,16,0,0),14)
		value.Font=Enum.Font.GothamBold
		View.fit(value,14)
		labels[i]=value
		local color=if i==1 then Color3.fromRGB(158,221,255) elseif i==2 then Color3.fromRGB(255,154,135) else Color3.fromRGB(152,235,196)
		local function mark(x:number,y:number,w:number,h:number,angle:number?,fill:Color3?)
			local f=View.frame(counters,"Detail",UDim2.fromOffset(w,h),UDim2.new(offset,x,0,y))
			f.AnchorPoint=Vector2.new(.5,.5)
			f.BackgroundColor3=fill or color
			f.Rotation=angle or 0
			return f
		end
		if i==1 then
			for sign=-1,1,2 do
				mark(10,12,2,15,sign*45)
				mark(10-sign*3,15,6,2,sign*45)
			end
		elseif i==2 then
			View.round(mark(10,11,12,10))
			mark(10,16,7,4)
			for x=8,12,4 do View.round(mark(x,12,3,3,0,View.Ink)) end
		else
			for x=7,13,6 do
				View.round(mark(x,9,5,5))
				View.round(mark(x,15,7,6),3)
			end
		end
	end
	local coin=View.frame(gold,"Ryo",UDim2.fromOffset(13,13),UDim2.new(.5,0,0,3))
	coin.AnchorPoint=Vector2.new(.5,0)
	coin.BackgroundColor3=View.Gold
	coin.Visible=false
	View.round(coin)
	View.frame(coin,"Center",UDim2.fromOffset(5,5),UDim2.fromOffset(4,4)).BackgroundColor3=View.Ink
	View.round(gold,7)
	local rim=View.rim(gold,View.Brass,1)
	rim.Enabled=false
	local function mode(enabled:boolean)
		toggle.Parent=if enabled then strip else panel
		gold.Parent=toggle.Parent
		counters.Visible=enabled
		coin.Visible=enabled
		rim.Enabled=enabled
		gold.BackgroundTransparency=if enabled then .1 else 1
		gold.BackgroundColor3=View.Ink
		gold.TextYAlignment=if enabled then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center
		gold.TextSize=if enabled then 14 else 16
		if not enabled then strip.Visible=false end
	end
	local function update(kills:number,deaths:number,assists:number)
		strip.Visible=panel.Visible and not Skills.busy() and not player:GetAttribute("StatsOpen")
		labels[1].Text=tostring(kills)
		labels[2].Text=tostring(deaths)
		labels[3].Text=tostring(assists)
	end
	return strip,mode,update
end

-- All values, art, cooldowns and interactions still belong to the desktop
-- HUD's live controls. Save geometry once so hybrid devices can switch back.
function TouchHUD.new(screen:ScreenGui,panel:Frame,scale:UIScale,buttons:{TextButton})
	Skills.mount(screen)
	local attack=attackButton(panel)
	local farm,farmDim=focusButton(panel,"Farm")
	local siege,siegeDim=focusButton(panel,"Siege")
	-- A held technique reserves the ring for its stick, branch and cancel. Leave visibility
	-- and slot positions owned by the hero controllers, even on a level-up.
	local items:{GuiObject}={}
	for i=1,Items.Slots do items[i]=panel:FindFirstChild("Item"..i) :: GuiObject end
	local masks:{[GuiObject]:UIScale}={}
	local buttonScales:{[GuiObject]:number}={}
	local function mask(button:GuiObject,hidden:boolean)
		local scale=masks[button]
		if not scale then
			if not hidden and not buttonScales[button] then return end
			scale=Instance.new("UIScale")
			scale.Parent=button
			masks[button]=scale
		end
		scale.Scale=if hidden then 0 else buttonScales[button] or 1
	end
	player:GetAttributeChangedSignal("TouchSkillHeld"):Connect(function()
		local owner=Skills.heldButton()
		mask(attack,owner~=nil)
		mask(farm,owner~=nil)
		mask(siege,owner~=nil)
		for _,item in items do mask(item,owner~=nil) end
		for _,button in buttons do
			mask(button,owner~=nil and button~=owner)
		end
	end)
	local home:{[GuiObject]:{size:UDim2,pos:UDim2}}={}
	local function find(name:string):GuiObject
		return panel:FindFirstChild(name) :: GuiObject
	end
	local function place(obj:GuiObject,x:number,y:number,w:number,h:number)
		if not home[obj] then home[obj]={size=obj.Size,pos=obj.Position} end
		obj.Size=UDim2.fromOffset(w,h)
		obj.Position=UDim2.fromOffset(x,y)
	end
	-- Keep the full transparent touch target. Only shrink the artwork and its
	-- overlays; the existing controls continue to own aim, cooldowns and books.
	local function compact(b:TextButton)
		local d=Layout.DiscSize
		local inset=(Layout.Size-d)/2
		local function child(name:string):GuiObject
			return b:FindFirstChild(name) :: GuiObject
		end
		place(child("Shadow"),inset-2,inset-1,d+4,d+4)
		for _,name in {"Disc","Book"} do place(child(name),inset,inset,d,d) end
		for _,name in {"Symbol","Dim"} do place(child(name),inset+3,inset+3,d-6,d-6) end
		place(child("Rank"),36,2,19,15)
		place(child("Hint"),1,34,54,15)
	end
	local stats=find("CharacterStats") :: Frame
	local enableAttackMenu=AttackMenu.mount(stats)
	local statsScale=Instance.new("UIScale",stats)
	local statsKey=find("StatsToggle"):FindFirstChild("Key") :: TextLabel
	local gold=find("Gold") :: TextLabel
	local toggle=find("StatsToggle")
	local strip,setInfoMode,updateInfo=matchInfo(screen,panel,toggle,gold)
	local active=false
	local function layout():boolean
		local enabled=Skills.enabled()
		local arena=player.Character and player.Character:GetAttribute("Arena")
		farm.Visible=enabled and not arena
		siege.Visible=enabled and not arena
		if enabled~=active then
			active=enabled
			screen.ScreenInsets=if enabled then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None
			attack.Visible=enabled
			enableAttackMenu(enabled)
			for _,name in {"CombatStats","Inventory","Cord","HeroName","Level","Portrait","XP","Health","Mana"} do
				find(name).Visible=not enabled
			end
			statsKey.Visible=not enabled
			setInfoMode(enabled)
			for _,b in buttons do
				(b:FindFirstChild("Key") :: TextLabel).Visible=not enabled
				if enabled then
					place(b,0,0,Layout.Size,Layout.Size)
					compact(b)
				end
			end
			if not enabled then
				for obj,saved in home do obj.Size=saved.size;obj.Position=saved.pos end
				panel.Position=UDim2.new(.5,0,1,-8)
				statsScale.Scale=1
				stats.Position=UDim2.fromOffset(0,-10)
			end
		end
		if not enabled then return false end
		local width,height=screen.AbsoluteSize.X,screen.AbsoluteSize.Y
		if width<=0 or height<=0 then return true end
		local s,center=Layout.metrics(width,height)
		scale.Scale=s
		panel.Size=UDim2.fromOffset(Layout.Width,Layout.Height)
		panel.Position=UDim2.new(0,center,1,-6)
		local right=(width-center)/s+Layout.Width/2
		local bottom=Layout.Height+6/s
		local placement=Layout.attackButtons(s,player:GetAttribute("MeleeButtonSize") :: string?,player:GetAttribute("MeleeButtonHeight") :: string?)
		attack.Position=UDim2.fromOffset(right-placement.x,bottom-placement.y)
		farm.Position=UDim2.fromOffset(right-Layout.FarmX,bottom-placement.farmY)
		siege.Position=UDim2.fromOffset(right-Layout.SiegeX,bottom-placement.siegeY)
		-- Reuse the mask so a spellbook release restores the user's actual
		-- hit areas and all of the artwork scales with its owning button.
		buttonScales[attack]=placement.size/Layout.AttackSize
		buttonScales[farm]=placement.side/Layout.Size
		buttonScales[siege]=placement.side/Layout.Size
		for button in buttonScales do mask(button,Skills.heldButton()~=nil) end
		-- A newly learned technique must not move a button under the thumb.
		for _,b in buttons do
			if not b.Visible then continue end
			local x,y=Layout.mobileSlot(b:GetAttribute("SkillIndex") :: number)
			b.Position=UDim2.fromOffset(right-x-Layout.Size/2,bottom-y-Layout.Size/2)
		end
		local infoWidth=if width<370 then 140 else 160
		local infoHeight=Layout.offerTop(width,height)-5
		strip.Size=UDim2.fromOffset(infoWidth,infoHeight)
		place(toggle,0,0,infoWidth-52,infoHeight)
		place(gold,infoWidth-48,0,48,infoHeight)
		local count,index=0,0
		for _,item in items do if item.Visible then count+=1 end end
		local top=Layout.Height
		for _,item in items do
			if not item.Visible then continue end
			index+=1
			local x,y,size=Layout.itemSlot(width,height,index,count)
			place(item,x,y,size,size)
			top=math.min(top,y)
		end
		local prompt=find("AbilityStatus")
		-- A second row can reach the outer favourites on a short phone.
		place(prompt,Layout.Width/2,top-5,268,math.min(38,top+36))
		local fit=math.min(1.2,(height-18)/382,(width-16)/352)
		statsScale.Scale=fit/s
		stats.Position=UDim2.fromOffset(Layout.Width/2+(width/2-center-176*fit)/s,bottom-(height/2-191*fit)/s)
		return true
	end
	for _,key in {"MeleeButtonSize","MeleeButtonHeight"} do
		player:GetAttributeChangedSignal(key):Connect(function()
			if active then layout() end
		end)
	end
	local function setReserved(reserved:boolean)
		if farmDim.Visible==reserved then return end
		farmDim.Visible=reserved
		siegeDim.Visible=reserved
	end
	return layout,setReserved,updateInfo
end
return TouchHUD
