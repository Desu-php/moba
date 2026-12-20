--!strict
-- Centres measured inward from the lower-right corner of the device-safe area.
local Layout = {
	Width=262, Height=100, AttackX=128, AttackY=128, AttackSize=82,
	Radius=92, Size=56, DiscSize=46, CancelSize=46,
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
	local scale = math.min(1.28, math.max(.76,h/444), w/656)
	local left = w*.23
	local right = w-242*scale
	return scale, (left+right)/2
end

-- Number clockwise from the lower left with slot 3 at the top. Reserve
-- locked slots so learning a technique never moves one under the thumb.
function Layout.slot(index: number, count: number): (number,number)
	local angle = math.pi/2 + (index-3)*2*math.pi/count
	return Layout.AttackX + Layout.Radius*math.cos(angle), Layout.AttackY + Layout.Radius*math.sin(angle)
end

-- Branches grow into the safe area above the held seal. A second tier
-- shares the same roots, so even the longest book fits without scrolling.
export type Leaf = {x:number, y:number, parent:number}
export type Branch = {leaves:{Leaf}, size:number, pitch:number, row:number, x:number, y:number, rootX:number, rootY:number}
function Layout.branch(w:number, h:number, x:number, y:number, count:number):Branch
	local size = math.clamp(math.floor(math.min(h/8, w/14)), 42, 60)
	local columns = if count <= 5 then count else math.ceil(count/2)
	local pitch = size + (if columns<=3 then 34 elseif columns==4 then 23 elseif w<640 then 9 else 14)
	local row = size+19
	local span = (columns-1)*pitch
	local high = count>columns
	local margin = pitch/2+5
	local cx = math.clamp(x, margin+span/2, math.max(margin+span/2,w-margin-span/2))
	local cy = math.max(58+size/2+(if high then row else 0), y-2*row)
	-- For a high slot on a short phone, move the fork inwards instead of
	-- covering the original touch.
	if y-cy < size*1.55 then
		cx = math.max(w*.23+size/2+span/2, x-size*1.85-span/2)
	end
	local leaves:{Leaf} = {}
	for i=1,count do
		local outer = i>columns
		local col = (i-1)%columns
		local width = if outer then count-columns else columns
		local parent = if outer then col+1 else 0
		table.insert(leaves,{x=cx+(col-(width-1)/2)*pitch, y=if outer then cy-row else cy, parent=parent})
	end
	return {leaves=leaves, size=size, pitch=pitch, rootX=x,rootY=y,row=row, x=cx, y=cy+row*.92}
end

-- Once the finger lifts, the attack ring is live again. Keep the tap
-- target just outside it for a pending world target, Kamui or item throw.
function Layout.pendingCancel(w:number,h:number):(number,number)
	local scale=Layout.metrics(w,h)
	return w-(Layout.AttackX-86)*scale,h-(Layout.AttackY+136)*scale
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

-- Include the gaps between neighbouring seals, but never wrap across a row.
function Layout.hit(branch:Branch, x:number, y:number):number?
	local best, distance = nil :: number?, math.huge
	for i,leaf in branch.leaves do
		local dx,dy = math.abs(x-leaf.x),math.abs(y-leaf.y)
		local d = dx*dx+dy*dy
		if dx<=branch.pitch*.51 and dy<=branch.row*.52 and d<distance then
			best,distance=i,d
		end
	end
	return best
end

return table.freeze(Layout)
