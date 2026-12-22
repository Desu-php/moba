--!strict
-- Centres measured inward from the lower-right corner of the device-safe area.
local Layout = {
	Width=262, Height=100, AttackX=128, AttackY=128, AttackSize=82,
	Size=56, DiscSize=46, CancelSize=46,
	FarmX=36, FarmY=93, SiegeX=36, SiegeY=163,
}

-- Only visible heroes take a row. Keep the local bar closest to its owner,
-- then lift overlapping bars by the minimum number of screen pixels.
export type Row = {x: number, y: number, half: number}
function Layout.heroRow(rows: {Row}, x: number, bottom: number, width: number): number
	local half = width / 2
	local y = bottom
	for _ = 1, #rows do
		local last = y
		for _, row in rows do
			if math.abs(x - row.x) < half + row.half + 2 and math.abs(y - row.y) < 16 then
				y = row.y - 16
			end
		end
		if y == last then break end
	end
	table.insert(rows, {x=x, y=y, half=half})
	return bottom - y
end

function Layout.metrics(w: number,h: number): (number,number)
	local scale = math.min(1.28, math.max(.76,h/444), w/680)
	local left = w*.23
	local right = w-242*scale
	return scale, (left+right)/2
end

-- Keep all nine skill slots fixed. A bigger kunai needs extra clearance
-- from the two diagonals, and the two side buttons move closer together.
function Layout.attackButtons(scale:number,size:string?,height:string?)
	local small,large=size=="Small",size=="Large"
	local shift=if height=="High" then 1 elseif height=="Low" then -1 else 0
	local travel=if small then 24 elseif large then 12 else 17
	local side=if large then 62 elseif small then math.clamp(math.ceil(42/scale),48,Layout.Size) else Layout.Size
	return {
		x=Layout.AttackX-(if large then 8 else 0),
		y=Layout.AttackY+shift*travel,
		size=if small then 68 elseif large then 96 else Layout.AttackSize,
		side=side,
		farmY=Layout.FarmY+(if large then 3 else 0),
		siegeY=Layout.SiegeY-(if large then 3 else 0),
	}
end

-- Pack usable items between the movement stick and the attack ring.
-- Use a second row on small phones instead of shrinking the hit area.
function Layout.itemSlot(w:number,h:number,index:number,count:number):(number,number,number)
	local scale,center=Layout.metrics(w,h)
	local size=math.max(46,math.ceil(42/scale))
	local pitch=size+5
	local right=(w-center)/scale-247
	local columns=math.max(1,math.floor((2*right+5)/pitch))
	local rows=math.ceil(count/columns)
	local across=math.ceil(count/rows)
	local row=math.floor((index-1)/across)
	local n=math.min(across,count-row*across)
	local span=n*pitch-5
	local start=math.min(right-span,(w*.55-center)/scale-span/2)
	return Layout.Width/2+start+(index-1)%across*pitch,Layout.Height-size-row*pitch,size
end

-- Leave room for target portraits directly below the two shop suggestions.
function Layout.offerTop(w:number,h:number):number
	local scale=Layout.metrics(w,h)
	return if h-math.ceil(265*scale)<134 then 33 else 44
end

-- A nine-button ring. Keep the right edge for tower and minion targeting.
-- The arc has flat sides to clear the square touch boxes and book markers.
-- Favourites follow the hero's fixed slots, spilling above the bag only
-- when needed. Learning a technique never moves an existing button.
local slots = {
	{214,128}, {200,193}, {140,221}, {70,221},
	{70,35}, {140,35}, {200,63},
	{282,179}, {256,237},
}
function Layout.mobileSlot(index:number):(number,number)
	local slot=slots[index]
	return slot[1],slot[2]
end

-- A short fan faces up. Near the top of the HUD it turns sideways so the
-- outer arc stays on screen. Positions never depend on unlocks or cooldowns.
export type Leaf = {x:number, y:number, parent:number}
export type Branch = {leaves:{Leaf}, size:number, pitch:number, row:number, x:number, y:number, rootX:number, rootY:number}
function Layout.branch(w:number,h:number,x:number,y:number,count:number):Branch
	local scale,bar=Layout.metrics(w,h)
	local right,top=bar+Layout.Width*scale/2,h-Layout.Height*scale-6
	local size=math.clamp(math.floor(math.min(h/8,w/14)),42,50)
	local radius,pitch=size/2,size+5
	local columns=if count<=3 then count else math.ceil(count/2)
	local bend=pitch*.34
	-- Leave a full 68 px drag even when pressed at an edge. The gap below
	-- a bottom slot beside the bag must accommodate the cancel button too.
	local bottom=y>h-52*scale
	local gap=if bottom and x-right<140 then 128 else 76+30*scale
	if x-columns*pitch*.64<right+radius then
		gap=math.max(gap,y-top+radius+1+bend)
	end
	local side=y<59+radius+gap+(if count>columns then pitch else 0)
	local origin=if side then y else x
	local low=if side then 59+radius else w*.23+radius+1
	local high=if side then h-radius-7 else w-radius-2
	-- Leave the right diagonal open for cancel when the inventory blocks
	-- a swipe to the left on a narrow device.
	if not side and bottom and x-right<110 then high=math.min(high,x+radius) end
	local flip=false
	if side and x-gap-pitch<right+radius+2 then
		-- A left-hand slot may have more room across the empty ring.
		if top-radius-4-low<(columns-1)*pitch and x+gap+pitch<w-radius-2 then
			flip=true
		else
			high=top-radius-4
		end
	end
	local capacity=math.max(1,math.min(columns,math.floor((high-low)/pitch)+1))
	local leaves:{Leaf}={}
	local forkX,forkY=x,y
	for tier=0,math.ceil(count/capacity)-1 do
		local n=math.min(capacity,count-tier*capacity)
		local room=2*math.min(origin-low,high-origin)/math.max(1,n-1)
		local step=math.clamp(room,pitch,pitch*(if tier==0 then 1.09 else 1.63))
		local shift=if columns*2==count then step*(if tier==0 then -.25 else .25) else 0
		local span=(n-1)*step/2
		local center=math.clamp(origin+shift,low+span,math.max(low+span,high-span))
		if tier==0 then
			local stem=gap*.47
			if side then
				forkX=x+(if flip then stem else -stem)
				forkY=(y+center)/2
			else
				forkX,forkY=(x+center)/2,y-stem
			end
		end
		for i=1,n do
			local offset=center-span+(i-1)*step
			local depth=gap+tier*pitch
			local d=depth-math.min((offset-origin)^2/(pitch*5.2),bend)
			local parent,nearest=0,math.huge
			-- Bow the ends towards the thumb, stopping short of the inner arc.
			for j=1,tier*capacity do
				local leaf=leaves[j]
				local across=math.abs((if side then leaf.y else leaf.x)-offset)
				if across<pitch then
					d=math.max(d,pitch+math.abs(if side then leaf.x-x else leaf.y-y))
				end
				if j>(tier-1)*capacity and across<nearest then parent,nearest=j,across end
			end
			local u,v=offset,y-d
			if side then u,v=x+(if flip then d else -d),offset end
			-- A fourth tier with a single seal would cover the movement
			-- stick. Attach it to the free side of the root instead.
			if side and not flip and tier>=3 and n==1 and u-radius<w*.23 and x+gap+radius<w then
				u,v,parent=x+gap,y,0
			end
			table.insert(leaves,{x=u,y=v,parent=parent})
		end
	end
	return {leaves=leaves,size=size,pitch=pitch,row=pitch,rootX=x,rootY=y,x=forkX,y=forkY}
end

-- Once the finger lifts, the attack ring is live again. Keep the tap
-- target just outside it for a pending world target, Kamui or item throw.
function Layout.pendingCancel(w:number,h:number):(number,number)
	local scale=Layout.metrics(w,h)
	return w-(Layout.AttackX-86)*scale,h-(Layout.AttackY+164)*scale
end

-- Keep cancel outside the 68 px full-range drag. Try diagonals first, then
-- shallower angles for the narrow strip between the inventory and a book.
local bearings = {-45,-135,0,180,-90,45,135,90,-25,-155,25,155,-20,-160,-30,-150}
-- The longer offsets are for a seal surrounded by other visible leaves.
local reaches = {104,92,128,152,176}
local margin = Layout.CancelSize/2+3

local function blocksBranch(branch:Branch,x:number,y:number,dx:number,dy:number):boolean
	for _,leaf in branch.leaves do
		local lx,ly=leaf.x-x,leaf.y-y
		if (lx-dx)^2+(ly-dy)^2<(branch.size/2+margin)^2 then return true end
		-- Perpendicular distance from the cross to the swipe towards this seal.
		local dot=lx*dx+ly*dy
		if dot>0 and dot<lx*lx+ly*ly and (lx*dy-ly*dx)^2<(lx*lx+ly*ly)*(Layout.CancelSize/2+1)^2 then
			return true
		end
	end
	return false
end

function Layout.cancel(w:number,h:number,x:number,y:number,branch:Branch?):(number,number)
	if w<2*margin or h<54+2*margin then return w/2,h/2 end
	local scale,center=Layout.metrics(w,h)
	local right=center+Layout.Width*scale/2+margin
	local top=h-Layout.Height*scale-6-margin
	local fallbackX,fallbackY=math.max(margin,x-reaches[1]),math.clamp(y,margin,h-margin)
	for _,reach in reaches do
		for _,angle in bearings do
			local cx=math.clamp(x+math.cos(math.rad(angle))*reach,margin,w-margin)
			local cy=math.clamp(y+math.sin(math.rad(angle))*reach,54+margin,h-margin)
			local dx,dy=cx-x,cy-y
			if dx*dx+dy*dy<=(68+Layout.CancelSize/2)^2 then continue end
			if branch then
				if (cx-branch.rootX)^2+(cy-branch.rootY)^2<(Layout.Size*scale/2+margin)^2 then continue end
				if blocksBranch(branch,x,y,dx,dy) then continue end
			end
			if cy<=top or cx>=right then return cx,cy end
			-- On very small viewports prefer crossing the status bar to
			-- covering a choice or shortening the usable aim distance.
			fallbackX,fallbackY=cx,cy
		end
	end
	return fallbackX,fallbackY
end

-- The centre belongs to the stick. Only enter a seal within its round
-- hit area; its corners must not catch swipes heading for the next tier.
function Layout.hit(branch:Branch, x:number, y:number):number?
	if (x-branch.rootX)^2+(y-branch.rootY)^2<=68^2 then return nil end
	local best,distance=nil :: number?,(branch.size/2+4)^2
	for i,leaf in branch.leaves do
		local d=(x-leaf.x)^2+(y-leaf.y)^2
		if d<distance then best,distance=i,d end
	end
	return best
end

return table.freeze(Layout)
