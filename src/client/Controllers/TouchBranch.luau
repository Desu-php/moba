--!strict
local I18n = require(script.Parent.Parent.Localization)
-- Reuse the seals, their art and the aiming stick across casts.
local View = require(script.Parent.MobaHUDView)
local Icons = require(script.Parent.HUDIcons)
local Layout = require(script.Parent.TouchLayout)
local cyan = Color3.fromRGB(112,241,228)
local muted = Color3.fromRGB(110,127,147)
local blocked = Color3.fromRGB(255,165,123)
local paper = Color3.fromRGB(255,231,178)
local half = Vector2.new(.5,.5)
local Branch = {}

local function disc(parent:Instance,name:string,diameter:number):Frame
	local f=View.frame(parent,name,UDim2.fromOffset(diameter,diameter),UDim2.new())
	f.AnchorPoint=half
	f.BackgroundColor3=View.Ink
	View.round(f)
	return f
end

local function label(parent:Instance,name:string,x:number,y:number,w:number,h:number,size:number):TextLabel
	local t=View.label(parent,name,UDim2.fromOffset(w,h),UDim2.fromOffset(x,y),size)
	t.Font=Enum.Font.GothamBold
	View.fit(t,size)
	return t
end

local function line(parent:Instance):Frame
	local f=View.frame(parent,"Branch",UDim2.new(),UDim2.new())
	f.AnchorPoint=half
	f.BackgroundColor3=View.Brass
	View.rim(f,View.Ink,1.5)
	return f
end

local function connect(f:Frame,x:number,y:number,u:number,v:number)
	local dx,dy=u-x,v-y
	f.Position=UDim2.fromOffset((x+u)/2,(y+v)/2)
	f.Size=UDim2.fromOffset(math.sqrt(dx*dx+dy*dy),2)
	f.Rotation=math.deg(math.atan2(dy,dx))
end

local function makeLeaf(parent:Frame,i:number)
	local stem=line(parent)
	local seal=disc(parent,"Option"..i,44)
	seal.ZIndex=2
	local rim=View.rim(seal,View.Brass,2)
	local icon=View.frame(seal,"Symbol",UDim2.new(1,-6,1,-6),UDim2.fromOffset(3,3))
	icon.BackgroundTransparency=1
	icon:SetAttribute("RoundArt",true)
	local shade=disc(seal,"Locked",1)
	shade.Size=UDim2.fromScale(1,1)
	shade.Position=UDim2.fromScale(.5,.5)
	shade.BackgroundTransparency=.5
	shade.ZIndex=3
	-- Leave the silhouette readable even before the technique is learned.
	local tag=View.frame(shade,"Tag",UDim2.fromOffset(34,17),UDim2.new(.5,0,1,-3))
	tag.AnchorPoint=half
	tag.BackgroundColor3=View.Ink
	View.round(tag,7)
	View.rim(tag,muted,1)
	local lock=View.frame(tag,"Lock",UDim2.fromOffset(9,7),UDim2.fromOffset(4,7))
	lock.BackgroundColor3=View.Brass
	View.round(lock,2)
	local handle=View.frame(lock,"Shackle",UDim2.fromOffset(5,5),UDim2.fromOffset(2,-4))
	handle.BackgroundTransparency=1
	View.round(handle)
	View.rim(handle,View.Brass,1.5)
	local badge=label(tag,"Requirement",14,0,18,17,12)
	badge.TextColor3=paper
	local marker=View.frame(seal,"Chosen",UDim2.fromOffset(8,8),UDim2.fromScale(.5,0))
	marker.AnchorPoint=half
	marker.BackgroundColor3=cyan
	marker.Rotation=45
	marker.ZIndex=4
	View.rim(marker,View.Ink,1.5)
	return {stem=stem,seal=seal,rim=rim,icon=icon,shade=shade,tag=tag,lock=lock,badge=badge,marker=marker}
end

local function art(icon:Frame,hero:string,id:string)
	local key=hero..":"..id
	if icon:GetAttribute("Art")==key then return end
	icon:SetAttribute("Art",key)
	icon:ClearAllChildren()
	Icons.draw(icon,hero,id)
end

function Branch.new(screen:ScreenGui)
	local tree=View.frame(screen,"TouchBranch",UDim2.fromScale(1,1),UDim2.new())
	tree.BackgroundTransparency=1
	tree.ZIndex=11
	tree.Visible=false
	local leaves:{typeof(makeLeaf(tree,1))}={}
	local trunk=line(tree)
	local fork=disc(tree,"Fork",9)
	fork.BackgroundColor3=View.Brass
	fork.ZIndex=2
	View.rim(fork,View.Ink,2)
	local panel=View.frame(screen,"TouchSelection",UDim2.fromOffset(116,48),UDim2.new(1,-8,0,5))
	panel.AnchorPoint=Vector2.new(1,0)
	panel.Visible=false
	panel.ZIndex=12
	panel.BackgroundColor3=View.Ink
	panel.BackgroundTransparency=.07
	View.round(panel,12)
	View.rim(panel,View.Brass,1.2)
	local focus=View.frame(panel,"SelectedIcon",UDim2.fromOffset(40,40),UDim2.fromOffset(4,4))
	focus.BackgroundTransparency=1
	focus:SetAttribute("RoundArt",true)
	local hint=label(panel,"Action",48,2,60,44,14)
	hint.Size=UDim2.new(1,-52,1,-4)
	hint.TextWrapped=true
	local cursor=disc(tree,"TouchRing",1)
	cursor.Size=UDim2.fromScale(1,1)
	cursor.Position=UDim2.fromScale(.5,.5)
	cursor.ZIndex=8
	cursor.Visible=false
	cursor.BackgroundTransparency=1
	local edge=View.rim(cursor,cyan,3)

	local stick=disc(screen,"AimStick",108)
	stick.ZIndex=12
	stick.Visible=false
	stick.BackgroundTransparency=.68
	View.rim(stick,cyan,1.5)
	local center=disc(stick,"Center",8)
	center.Position=UDim2.fromScale(.5,.5)
	center.BackgroundColor3=paper
	local knob=disc(stick,"Thumb",32)
	knob.BackgroundTransparency=.15
	View.rim(knob,cyan,2.5)

	local cancel=Instance.new("TextButton")
	cancel.Name="CancelAim"
	cancel.AnchorPoint=half
	cancel.Text="×"
	cancel.Font=Enum.Font.GothamBold
	cancel.TextSize=32
	cancel.TextColor3=Color3.fromRGB(255,200,172)
	cancel.BackgroundColor3=View.Ink
	cancel.BackgroundTransparency=.1
	cancel.Visible=false
	cancel.ZIndex=14
	cancel.Size=UDim2.fromOffset(Layout.CancelSize,Layout.CancelSize)
	View.round(cancel)
	View.rim(cancel,View.Ember,2)
	cancel.Parent=screen

	local function placeCancel(origin:Vector2?,layout:Layout.Branch?):Vector2
		local size=screen.AbsoluteSize
		local x,y
		if origin then
			x,y=Layout.cancel(size.X,size.Y,origin.X,origin.Y,layout)
		else
			x,y=Layout.pendingCancel(size.X,size.Y)
		end
		cancel.Position=UDim2.fromOffset(x,y)
		cancel.BackgroundColor3=View.Ink
		cancel.Visible=true
		return Vector2.new(x,y)
	end

	local function open(button:TextButton,count:number):Layout.Branch?
		cursor.Parent=button
		cursor.Visible=true
		tree.Visible=count>1
		if not tree.Visible then return nil end
		local root=button.AbsolutePosition+button.AbsoluteSize/2-screen.AbsolutePosition
		local layout=Layout.branch(screen.AbsoluteSize.X,screen.AbsoluteSize.Y,root.X,root.Y,count)
		local x,y=layout.x,layout.y
		local dx,dy=x-root.X,y-root.Y
		local trim=math.min(1,button.AbsoluteSize.Y*.54/math.max(1,math.sqrt(dx*dx+dy*dy)))
		connect(trunk,root.X+dx*trim,root.Y+dy*trim,x,y)
		fork.Position=UDim2.fromOffset(x,y)
		for i=1,math.max(count,#leaves) do
			local node=leaves[i] or makeLeaf(tree,i)
			leaves[i]=node
			local leaf=layout.leaves[i]
			node.seal.Visible=i<=count
			node.stem.Visible=i<=count
			if not leaf then continue end
			local parent=layout.leaves[leaf.parent]
			connect(node.stem,if parent then parent.x else x,if parent then parent.y else y,leaf.x,leaf.y)
			node.seal.Size=UDim2.fromOffset(layout.size,layout.size)
			node.seal.Position=UDim2.fromOffset(leaf.x,leaf.y)
		end
		return layout
	end

	local function option(i:number,hero:string,id:string,active:boolean,badge:string?,cooling:boolean)
		local node=leaves[i]
		art(node.icon,hero,id)
		node.shade.Visible=badge~=nil
		I18n.set(node.badge, badge or "")
		node.tag.Size=UDim2.fromOffset(if badge=="" then 17 else 34,17)
		node.lock.Visible=not cooling
		node.badge.Position=UDim2.fromOffset(if cooling then 1 else 14,0)
		node.badge.Size=UDim2.fromOffset(if cooling then 32 else 18,17)
		node.marker.Visible=active
		node.rim.Thickness=if active then 3 else 1.5
		node.rim.Color=if active then cyan elseif badge then muted else View.Brass
		node.stem.BackgroundColor3=node.rim.Color
	end

	local function describe(hero:string,id:string,cost:number,reason:string?,over:boolean)
		local unavailable=reason~=nil
		-- The finger can cover the chosen seal. Mirror its artwork at the top.
		local message=reason or (if id=="NejiEye" then "↑ Вдаль  ↓ Вокруг" else nil)
		local width=if message then math.clamp((screen.AbsoluteSize.X-470)/2-12,126,208)
			elseif cost>0 then 90 else 48
		panel.Size=UDim2.fromOffset(width,48)
		panel.Visible=not over
		art(focus,hero,id)
		hint.Visible=width>48
		I18n.set(hint, message or tostring(cost))
		hint.TextColor3=if unavailable then blocked else cyan
		edge.Color=if over then View.Ember elseif unavailable then muted else cyan
		cancel.BackgroundColor3=if over then View.Ember else View.Ink
	end

	local function aim(origin:Vector2,delta:Vector2?,locked:boolean,show:boolean)
		tree.Visible=not locked and show
		stick.Visible=locked or delta~=nil
		if not stick.Visible then return end
		stick.Position=UDim2.fromOffset(origin.X,origin.Y)
		local scale=if delta then 38/math.max(38,delta.Magnitude) else 0
		knob.Position=UDim2.fromOffset(54+(if delta then delta.X*scale else 0),54+(if delta then delta.Y*scale else 0))
	end

	local function close()
		panel.Visible=false
		cursor.Visible=false
		cancel.Visible=false
		tree.Visible=false
		stick.Visible=false
	end

	return {open=open,option=option,describe=describe,aim=aim,close=close,cancel=cancel,placeCancel=placeCancel}
end
return Branch
