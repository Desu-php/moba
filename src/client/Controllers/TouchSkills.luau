--!strict
-- One finger owns the book, stick and release. The movement stick stays independent.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local Loadout = require(script.Parent.TouchLoadout)
local Layout = require(script.Parent.TouchLayout)
local Branch = require(script.Parent.TouchBranch)
local Overlay = require(script.Parent.CombatOverlay)
local Abilities = require(script.Parent.AbilityController)
local Targeting = require(script.Parent.AbilityTargeting)
local CombatInput = require(script.Parent.InputController)
local Rounds = require(script.Parent.RoundController)
local Throw = require(script.Parent.ItemThrowInput)
local Lesson = require(script.Parent.TrainingLesson)
local player = Players.LocalPlayer
local Skills = {}
export type Choice = Loadout.Choice
type Resolve = () -> ({Choice},boolean)
type Binding = {resolve:Resolve,blocked:()->boolean}
local bindings:{[TextButton]:Binding}={}
type Status = {reason:string?, badge:string?, cost:number, cooling:boolean}
type Gesture = {
	input:InputObject, button:TextButton, resolve:Resolve, choices:{Choice}, book:boolean,
	start:Vector2, layout:Layout.Branch?, cancelCenter:Vector2, index:number, hover:number?, since:number, rest:Vector2?, primary:number?,
	aimCenter:Vector2?, trail:Vector2?, rearm:Vector2?, delta:Vector2?, cancel:boolean, blocked:()->boolean,
	status:{Status}, nextUpdate:number, nextPreview:number,
}
local held:Gesture? = nil
local screen:ScreenGui
local view:typeof(Branch.new(screen))
local settle = .16 -- Resting on a leaf turns it into a stick in any direction.

function Skills.enabled():boolean
	return Input.PreferredInput==Enum.PreferredInput.Touch
end

function Skills.binding(button:TextButton):Binding?
	return bindings[button]
end

local function primary(button:TextButton,choices:{Choice}):number?
	local group=button:GetAttribute("SkillIndex")
	if typeof(group)~="number" then return nil end
	local model=player.Character
	local form=if model then (model:GetAttribute("MadaraForm") or 0) :: number else 0
	return Loadout.primary(tostring(player:GetAttribute("HeroId")),group,choices,form,Abilities.IsUnlocked)
end

-- The two HUD families and the actual gesture use the same live menu.
function Skills.cover(button:TextButton):string?
	if not Skills.enabled() then return nil end
	local binding=bindings[button]
	if not binding then return nil end
	local list,book=binding.resolve()
	if not book then return nil end
	local index=primary(button,list)
	return if index then list[index].id else nil
end

local function position(input:InputObject):Vector2
	return Vector2.new(input.Position.X,input.Position.Y)-screen.AbsolutePosition
end

local function clear()
	if not held then return end
	held=nil
	player:SetAttribute("TouchSkillHeld",nil)
	view.close()
	Targeting.Clear()
end

local function aimId(choice:Choice):string?
	-- The planetary charge itself is a self cast. Its final step takes the target.
	local id=if choice.quick=="PlanetaryRasengan" then "PlanetaryRasenganAim" else choice.id
	return if id~="ObitoTravel" and Targeting.IsTargeted(id) then id else nil
end

local function status(choice:Choice):Status
	local reason,left,cost,level=Abilities.TouchStatus(choice.id,choice.quick)
	local badge:string?=nil
	if level then badge=tostring(level)
	elseif left>0 then
		badge=tostring(math.ceil(left)).." с"
		reason=reason or string.format("Перезарядка · ещё %.1f с",math.ceil(left*10)/10)
	elseif reason then badge="" end
	return {reason=reason,badge=badge,cost=cost,cooling=left>0}
end

local function matches(a:Choice,b:Choice?):boolean
	return b~=nil and a.id==b.id and a.quick==b.quick and a.command==b.command
end

local function refresh(g:Gesture,now:number):boolean
	local dirty=false
	if g.index>0 then
		-- A charged replacement (e.g. Kirin) can appear while the book is open.
		-- Refresh siblings in place, but never repurpose the held slot.
		local current,book=g.resolve()
		if book~=g.book or #current~=#g.choices or not matches(g.choices[g.index],current[g.index]) then
			clear()
			Abilities.SelectionChanged()
			return false
		end
		for i,choice in current do
			if not matches(choice,g.choices[i]) then dirty=true;break end
		end
		g.choices=current
	end
	local first=0
	for i,choice in g.choices do
		local state=status(choice)
		local before=g.status[i]
		if not before or before.reason~=state.reason or before.cost~=state.cost or before.badge~=state.badge or before.cooling~=state.cooling then
			dirty=true
		end
		g.status[i]=state
		if first==0 and not state.reason then first=i end
	end
	if g.index==0 then g.index=g.primary or math.max(1,first) end
	g.nextUpdate=now+.1
	return dirty
end

local function paint(g:Gesture)
	local hero=tostring(player:GetAttribute("HeroId"))
	local choice=g.choices[g.index]
	local state=g.status[g.index]
	if g.layout and not g.aimCenter then
		for i,entry in g.choices do
			local s=g.status[i]
			view.option(i,hero,entry.id,i==g.index and not s.reason and not g.cancel,s.badge,s.cooling)
		end
	end
	view.describe(hero,choice.id,state.cost,state.reason,g.cancel)
end

local function preview(g:Gesture,now:number)
	local id=aimId(g.choices[g.index])
	if g.cancel or g.status[g.index].reason or not id then
		Targeting.Clear()
	else
		if id=="Neji64" then
			local target,_,point=Targeting.TouchGrab(g.delta)
			if point then Targeting.Preview(id,point,target) else Targeting.Clear() end
		else
			local point=Targeting.TouchPoint(id,g.delta)
			if point then Targeting.Preview(id,point) else Targeting.Clear() end
		end
	end
	g.nextPreview=now+(if g.delta then 1/30 else .06)
end

local function move(g:Gesture,now:number)
	local p=position(g.input)
	local over=(p-g.cancelCenter).Magnitude<=Layout.CancelSize/2
	local dirty=g.cancel~=over
	if now>=g.nextUpdate then
		dirty=refresh(g,now) or dirty
		if held~=g then return end
		if g.aimCenter and g.status[g.index].reason then
			-- Restore the branch. A finger already over a neighbour must
			-- move deliberately before the new technique can be selected.
			g.aimCenter,g.hover,g.rearm=nil,nil,p
			dirty=true
			g.cancelCenter=view.placeCancel(g.start,g.layout)
		end
	end
	if g.rearm and (p-g.rearm).Magnitude>10 then g.rearm=nil end
	g.cancel=over
	local layout=g.layout
	local previous=g.delta
	g.delta=nil
	if not over and not g.rearm then
		if layout and not g.aimCenter then
			-- Keep the full stick travel free, even for an off-centre press.
			local hit=if not g.hover and (p-g.start).Magnitude<=68 then nil else Layout.hit(layout,p.X,p.Y)
			if hit then
				if hit~=g.hover then
					g.hover,g.since,g.index,g.rest,g.trail=hit,now,hit,p,nil
					g.status[hit]=status(g.choices[hit])
					dirty=true
				elseif g.rest and (p-g.rest).Magnitude>8 then
					-- Passing through a nearby seal is not a hold on that seal.
					g.since,g.rest=now,p
				elseif now-g.since>=settle and not g.status[hit].reason then
					-- Re-anchor only on a deliberate hold. A moving finger must
					-- be able to reach the cross it already saw during a swipe.
					g.since,g.rest=math.huge,nil
					if aimId(g.choices[hit]) then
						g.aimCenter=p
						g.cancelCenter=view.placeCancel(p,nil)
					else
						-- Self casts keep the other options available.
						local leaf=layout.leaves[hit]
						g.cancelCenter=view.placeCancel(Vector2.new(leaf.x,leaf.y),layout)
					end
					dirty=true
				end
			elseif g.hover then
				-- Keep aiming from the last leaf on a flick, but don't lock
				-- the stick in a gap on the way to a more distant choice.
				local leaf=layout.leaves[g.hover]
				if not g.status[g.index].reason and aimId(g.choices[g.index]) then
					g.trail=Vector2.new(leaf.x,leaf.y)
				end
				g.hover=nil
				dirty=true
			end
		end
		if g.aimCenter or not g.hover then
			local offset=p-(g.aimCenter or g.trail or g.start)
			if offset.Magnitude>10 then g.delta=offset end
		end
	end
	if (previous==nil)~=(g.delta==nil) then dirty=true end
	local canAim=not over and not g.status[g.index].reason and aimId(g.choices[g.index])~=nil
	view.aim(g.aimCenter or g.trail or g.start,if canAim then g.delta else nil,canAim and g.aimCenter~=nil,layout~=nil and not g.aimCenter)
	if dirty then
		paint(g)
		g.nextPreview=0
	end
	if now>=g.nextPreview then preview(g,now) end
end

local function valid(g:Gesture):boolean
	return screen.Enabled and Skills.enabled() and not g.blocked() and g.button.Visible and Rounds.Accepts(Rounds.Current())
end

local function release(input:InputObject)
	local g=held
	if not g or input~=g.input then return end
	if input.UserInputState~=Enum.UserInputState.End or not valid(g) then clear(); return end
	move(g,os.clock())
	if held~=g then return end
	clear()
	if g.cancel then
		if not g.status[g.index].reason and aimId(g.choices[g.index]) then Lesson.observe("Cancel") end
		return
	end
	local choice=g.choices[g.index]
	local current,book=g.resolve()
	local live=current[g.index]
	if book~=g.book or not matches(choice,live) or (g.primary==g.index and primary(g.button,current)~=g.index) then
		Abilities.SelectionChanged()
		return
	end
	local delta=g.delta
	if choice.id=="NejiEye" and delta and math.abs(delta.Y)>=math.clamp(g.button.AbsoluteSize.Y*.49,21,34)
		and math.abs(delta.Y)>math.abs(delta.X) then
		CombatInput.ChangeSight(-delta.Y)
		return
	end
	local reason=status(choice).reason
	if reason then Abilities.RejectTouch(reason);return end
	Abilities.ReleaseTouch(choice.id,choice.quick,choice.command,delta)
end

function Skills.bind(button:TextButton,blocked:()->boolean,resolve:Resolve,desktop:()->())
	bindings[button]={blocked=blocked,resolve=resolve}
	button.Activated:Connect(function(input:InputObject)
		if input.UserInputType~=Enum.UserInputType.Touch and not Skills.enabled() then desktop() end
	end)
	button.InputBegan:Connect(function(input:InputObject)
		if input.UserInputType~=Enum.UserInputType.Touch or held or not Skills.enabled() or blocked() or not view then return end
		if not screen.Enabled or not Rounds.Accepts(Rounds.Current()) or not button.Visible or Abilities.SelectedAbility()=="ObitoTravel" then return end
		local choices,book=resolve()
		if #choices==0 then Abilities.SelectionChanged(); return end
		CombatInput.StopTouchAttack()
		Abilities.CancelCloneCommand()
		local now=os.clock()
		local start=position(input)
		local layout=view.open(button,if book then #choices else 0)
		local g:Gesture={input=input,button=button,resolve=resolve,choices=choices,book=book,start=start,
			index=0,primary=if book then primary(button,choices) else nil,cancel=false,since=now,blocked=blocked,status={},nextUpdate=0,nextPreview=0,
			layout=layout,cancelCenter=view.placeCancel(start,layout)}
		held=g
		player:SetAttribute("TouchSkillHeld",true)
		refresh(g,now)
		paint(g)
		preview(g,now)
	end)
end

function Skills.busy():boolean return held~=nil end
function Skills.heldButton():TextButton?
	local g=held
	return if g then g.button else nil
end

function Skills.mount(gui:ScreenGui)
	screen=gui
	view=Branch.new(screen)
	view.cancel.Activated:Connect(function()
		if not held then
			if Abilities.SelectedAbility() or Throw.selected() then Lesson.observe("Cancel") end
			Abilities.CancelCloneCommand()
		end
	end)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		clear()
		view.cancel.Visible=false
	end)
	screen:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not screen.Enabled then clear() end
	end)
	Overlay.watch(player,clear)
	Input.TouchMoved:Connect(function(input:InputObject)
		local g=held
		if g and input==g.input then
			if input.UserInputState==Enum.UserInputState.Cancel then clear() else move(g,os.clock()) end
		end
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
			local pending=Skills.enabled() and (Abilities.SelectedAbility()~=nil or Throw.selected()~=nil)
			if pending and not view.cancel.Visible then view.placeCancel(nil,nil)
			elseif not pending then view.cancel.Visible=false end
			return
		end
		if not valid(g) or g.input.UserInputState==Enum.UserInputState.Cancel then clear(); return end
		local now=os.clock()
		if now>=g.nextPreview or now>=g.nextUpdate then move(g,now) end
	end)
end
return Skills
