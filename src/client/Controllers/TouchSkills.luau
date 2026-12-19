--!strict
-- One finger owns the selector until release, even outside the original button.
-- The movement stick and other touches cannot commit this selection.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Icons = require(script.Parent.HUDIcons)
local Layout = require(script.Parent.TouchLayout)
local Abilities = require(script.Parent.AbilityController)
local Targeting = require(script.Parent.AbilityTargeting)
local CombatInput = require(script.Parent.InputController)
local Rounds = require(script.Parent.RoundController)
local Throw = require(script.Parent.ItemThrowInput)
local player = Players.LocalPlayer
local Skills = {}
export type Choice = {id:string,name:string,quick:string?,command:string?}
type Resolve = () -> ({Choice},boolean)
type Gesture = {
	input:InputObject, button:TextButton, resolve:Resolve, choices:{Choice}, book:boolean,
	start:Vector2, anchorY:number, aimCenter:Vector2?, delta:Vector2?, index:number,
	cancel:boolean, nextRepeat:number, step:number, blocked:()->boolean,
}
local held:Gesture? = nil
local cancel:TextButton
local panel:Frame
local cursor:Frame
local upper:TextLabel
local lower:TextLabel
local row:Frame
local title:TextLabel
local cost:TextLabel
local count:TextLabel
local hint:TextLabel
local icon:Frame
local nextPreview = 0

function Skills.enabled():boolean
	return Input.PreferredInput==Enum.PreferredInput.Touch
end

local function position(input:InputObject):Vector2
	return Vector2.new(input.Position.X,input.Position.Y)
end

local function clear()
	if not held then return end
	held=nil
	player:SetAttribute("TouchSkillHeld",nil)
	panel.Visible=false
	cursor.Visible=false
	cancel.Visible=false
	Targeting.Clear()
end

local function aimId(choice:Choice):string
	-- The planetary charge itself is a self cast. Its final step takes the target.
	return if choice.quick=="PlanetaryRasengan" then "PlanetaryRasenganAim" else choice.id
end

local function paint(g:Gesture)
	local choice = g.choices[g.index]
	local n = #g.choices
	local expanded = g.book and n>1 and not g.aimCenter
	panel.Size=UDim2.fromOffset(222,if expanded then 128 else 88)
	row.Position=UDim2.fromOffset(5,if expanded then 25 else 5)
	hint.Position=UDim2.fromOffset(if expanded then 45 else 5,if expanded then 104 else 64)
	hint.Size=UDim2.fromOffset(if expanded then 171 else 212,19)
	upper.Text = if expanded then "▲   "..g.choices[g.index%n+1].name else ""
	lower.Text = if expanded then "▼   "..g.choices[1+(g.index-2)%n].name else ""
	title.Text = choice.name
	count.Text = if expanded then g.index.."/"..n else ""
	local code = tostring(player:GetAttribute("HeroId"))..":"..choice.id
	if icon:GetAttribute("Art")~=code then
		icon:SetAttribute("Art",code)
		icon:ClearAllChildren()
		Icons.draw(icon,tostring(player:GetAttribute("HeroId")),choice.id)
	end
	local reason:string?
	local remaining:number=0
	local price:number=0
	if choice.quick then
		reason,remaining,price=Abilities.QuickStatus(choice.quick)
	else
		reason,remaining,price=Abilities.AbilityUnavailable(choice.id),Abilities.Remaining(choice.id),Abilities.Cost(choice.id)
	end
	cost.TextColor3 = if reason or remaining>0 then Color3.fromRGB(255,161,120) else Color3.fromRGB(144,214,255)
	cost.Text = reason or (if remaining>0 then string.format("Откат  %.1f с",remaining) elseif price and price>0 then tostring(price).." чакры" else "Без затрат")
	local aim = Targeting.IsTargeted(aimId(choice)) and choice.id~="ObitoTravel"
	hint.Text = if g.cancel then "Отпусти для отмены"
		elseif choice.id=="NejiEye" then "↑ Взгляд вдаль   ↓ Вокруг"
		elseif aim and expanded then "←  Сдвинь для прицела"
		elseif aim and g.delta then "Отпусти для удара"
		elseif aim then "Автоприцел"
		elseif expanded then "↕  Выбор техники" else "Отпусти для применения"
	hint.TextColor3 = if g.cancel then Color3.fromRGB(255,141,100) else View.Brass
end

local function move(g:Gesture,now:number)
	local p=position(g.input)
	local origin=cancel.AbsolutePosition+cancel.AbsoluteSize/2
	local over=(p-origin).Magnitude<cancel.AbsoluteSize.X*.68
	if g.cancel~=over then
		g.cancel=over
		if over then Targeting.Clear() end
		cancel.BackgroundColor3=if over then View.Ember else View.Ink
		paint(g)
	end
	if over then return end
	local choice=g.choices[g.index]
	if g.book and #g.choices>1 and not g.aimCenter then
		-- Pulling left fixes the spell and starts a fresh two-axis aiming stick.
		if g.start.X-p.X>g.step*2 and choice.id~="ObitoTravel" and Targeting.IsTargeted(aimId(choice)) then
			g.aimCenter=p
			paint(g)
		else
			local nextIndex, distance=Layout.select(g.index,#g.choices,g.anchorY-p.Y,g.step)
			local edge=Gui:GetGuiInset()
			if distance~=0 then
				g.anchorY-=distance
				g.nextRepeat=now+.48
			elseif p.Y+edge.Y<18 and g.start.Y-p.Y>g.step and now>=g.nextRepeat then
				nextIndex=g.index%#g.choices+1
				g.nextRepeat=now+.29
			end
			if g.index~=nextIndex then
				g.index=nextIndex
				nextPreview=0
				Targeting.Clear()
				paint(g)
			end
			return
		end
	end
	local offset=p-(g.aimCenter or g.start)
	g.delta=if offset.Magnitude>10 then offset else nil
end

local function valid(g:Gesture):boolean
	return Skills.enabled() and not g.blocked() and g.button.Visible and Rounds.Accepts(Rounds.Current())
end

local function release(input:InputObject)
	local g=held
	if not g or input~=g.input then return end
	if input.UserInputState~=Enum.UserInputState.End or not valid(g) then clear(); return end
	move(g,os.clock())
	clear()
	if g.cancel then return end
	local choice=g.choices[g.index]
	-- A charge, stance or rank may have changed while the button was held.
	-- Never silently cast the replacement that moved into the same slot.
	local current,book=g.resolve()
	local live=current[g.index]
	if book~=g.book or not live or live.id~=choice.id or live.quick~=choice.quick or live.command~=choice.command then
		Abilities.SelectionChanged()
		return
	end
	local delta=g.delta
	if choice.id=="NejiEye" and delta and math.abs(delta.Y)>=g.step and math.abs(delta.Y)>math.abs(delta.X) then
		CombatInput.ChangeSight(-delta.Y)
		return
	end
	Abilities.ReleaseTouch(choice.id,choice.quick,choice.command,delta)
end

function Skills.bind(button:TextButton,blocked:()->boolean,resolve:Resolve,desktop:()->())
	button.Activated:Connect(function(input:InputObject)
		if input.UserInputType~=Enum.UserInputType.Touch and not Skills.enabled() then desktop() end
	end)
	button.InputBegan:Connect(function(input:InputObject)
		if input.UserInputType~=Enum.UserInputType.Touch or held or not Skills.enabled() or blocked() or not panel then return end
		if not Rounds.Accepts(Rounds.Current()) or not button.Visible then return end
		if Abilities.SelectedAbility()=="ObitoTravel" then return end
		local choices,book=resolve()
		if #choices==0 then Abilities.SelectionChanged(); return end
		CombatInput.StopTouchAttack()
		Abilities.CancelCloneCommand()
		local p=position(input)
		local g:Gesture={input=input,button=button,resolve=resolve,choices=choices,book=book,start=p,
			anchorY=p.Y,index=1,cancel=false,nextRepeat=os.clock()+.5,step=math.clamp(button.AbsoluteSize.Y*.49,21,34),blocked=blocked}
		held=g
		player:SetAttribute("TouchSkillHeld",true)
		nextPreview=0
		panel.Visible=true
		cursor.Parent=button
		cursor.Visible=true
		cancel.BackgroundColor3=View.Ink
		cancel.Visible=true
		paint(g)
	end)
end

function Skills.busy():boolean return held~=nil end

function Skills.mount(screen:ScreenGui)
	local function label(parent:GuiObject,name:string,x:number,y:number,w:number,h:number,size:number):TextLabel
		local t=View.label(parent,name,UDim2.fromOffset(w,h),UDim2.fromOffset(x,y),size)
		t.Font=Enum.Font.GothamBold
		View.fit(t,size)
		return t
	end
	panel=View.frame(screen,"TouchSelection",UDim2.fromOffset(222,128),UDim2.new())
	panel.AnchorPoint=Vector2.new(1,.5)
	panel.Visible=false
	panel.ZIndex=12
	panel.BackgroundColor3=View.Ink
	panel.BackgroundTransparency=.06
	View.round(panel,14)
	View.rim(panel,View.Brass,1.5)
	local scale=Instance.new("UIScale",panel)
	upper=label(panel,"Up",10,3,202,20,14)
	lower=label(panel,"Down",10,83,202,20,14)
	upper.TextColor3=Color3.fromRGB(182,200,217)
	lower.TextColor3=upper.TextColor3
	row=View.frame(panel,"Selected",UDim2.fromOffset(212,56),UDim2.fromOffset(5,25))
	row.BackgroundColor3=Color3.fromRGB(45,63,84)
	View.round(row,10)
	local arrow=label(row,"Arrow",0,0,17,56,15)
	arrow.Text="▶"
	arrow.TextColor3=View.Ember
	icon=View.frame(row,"Symbol",UDim2.fromOffset(40,40),UDim2.fromOffset(17,8))
	icon:SetAttribute("RoundArt",true)
	icon.BackgroundTransparency=1
	title=label(row,"Name",61,4,146,23,16)
	title.TextColor3=Color3.fromRGB(255,231,178)
	cost=label(row,"Cost",61,27,146,24,13)
	cost.TextWrapped=true
	count=label(panel,"Index",7,104,38,19,13)
	hint=label(panel,"Action",45,104,171,19,13)
	cursor=View.frame(panel,"TouchRing",UDim2.fromScale(1,1),UDim2.new())
	cursor.ZIndex=8
	cursor.Visible=false
	cursor.BackgroundTransparency=1
	View.round(cursor)
	View.rim(cursor,Color3.fromRGB(115,243,237),3)
	cancel=Instance.new("TextButton")
	cancel.Name="CancelAim"
	cancel.AnchorPoint=Vector2.new(.5,.5)
	cancel.Text="×"
	cancel.Font=Enum.Font.GothamBold
	cancel.TextSize=32
	cancel.TextColor3=Color3.fromRGB(255,200,172)
	cancel.BackgroundColor3=View.Ink
	cancel.BackgroundTransparency=.1
	cancel.Visible=false
	cancel.ZIndex=13
	View.round(cancel)
	View.rim(cancel,View.Ember,2)
	cancel.Parent=screen
	cancel.Activated:Connect(function()
		if not held then Abilities.CancelCloneCommand() end
	end)
	local function resize()
		clear()
		local w,h=screen.AbsoluteSize.X,screen.AbsoluteSize.Y
		local unit=math.clamp(h/394,.8,1.16)
		scale.Scale=unit
		panel.Position=UDim2.new(1,-10,0,math.min(h*.34,146*unit))
		local s=Layout.metrics(w,h)
		cancel.Position=UDim2.new(1,-math.max(267*s,260*unit),0,math.min(h*.34,146*unit))
		cancel.Size=UDim2.fromOffset(math.max(44,52*unit),math.max(44,52*unit))
	end
	resize()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Input.TouchMoved:Connect(function(input)
		local g=held
		if g and input==g.input then move(g,os.clock()) end
	end)
	Input.TouchEnded:Connect(release)
	Input.WindowFocusReleased:Connect(clear)
	Gui.MenuOpened:Connect(clear)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(clear)
	player.CharacterRemoving:Connect(clear)
	player:GetAttributeChangedSignal("HeroId"):Connect(clear)
	Rounds.Watch(clear)
	Run.Heartbeat:Connect(function()
		local g=held
		if not g then
			cancel.Visible=Skills.enabled() and (Abilities.SelectedAbility()~=nil or Throw.selected()~=nil)
			return
		end
		if not valid(g) or g.input.UserInputState==Enum.UserInputState.Cancel then clear(); return end
		local now=os.clock()
		if now<nextPreview then return end
		nextPreview=now+.06
		move(g,now)
		paint(g)
		local id=aimId(g.choices[g.index])
		if g.cancel or not Targeting.IsTargeted(id) or id=="ObitoTravel" then return end
		local point=Targeting.TouchPoint(id,g.delta)
		if point then Targeting.Preview(id,point) else Targeting.Clear() end
	end)
end
return Skills
