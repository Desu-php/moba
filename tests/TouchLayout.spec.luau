--!strict
local Layout = require("../src/client/Controllers/TouchLayout")
local HUD = require("../src/client/Controllers/HUDLayout")
local Movement = require("../src/client/Controllers/TouchMovement")
local Items = require("../src/shared/Config/ItemConfig")
local Portraits = require("../src/client/Controllers/MeleePortraits")
for id,item in Items.Items do
	assert((Items.Members["Активные"][id]==true)==(item.Throw~=nil or item.ActiveCooldown~=nil),id)
end
local rows: {Layout.Row} = {}
assert(Layout.heroRow(rows,320,120,74)==0)
assert(Layout.heroRow(rows,330,123,66)==19)
assert(Layout.heroRow(rows,220,120,66)==0)
for i=4,10 do Layout.heroRow(rows,310+i,121-i,66) end
for i,a in rows do
	for j=1,i-1 do
		local b=rows[j]
		assert(math.abs(a.x-b.x)>=a.half+b.half+2 or math.abs(a.y-b.y)>=16,"overlapping health bars")
	end
end
local sizes = {
	{720,360},{756,369},{896,393},{1024,600},{1133,744},{1194,834},{1280,800},{2048,1536},
	{512,302},{520,320},{544,312},{568,320},{640,360},{667,375},{705,338},{730,354},{750,381},
	{812,375},{844,390},{852,393},{874,402},{896,414},{932,430},{960,540},{820,720},{900,720},
	{1024,768},{1180,820},{1280,720},{1366,1024},
}
local presets=0
for _,screen in sizes do
	local w,h=screen[1],screen[2]
	local s,center=Layout.metrics(w,h)
	local left,right=center-Layout.Width*s/2,center+Layout.Width*s/2
	assert(left>Movement.diameter(w,h)*1.15, "inventory overlaps stick")
	assert(Layout.DiscSize < Layout.Size)
	local portraitSize,_,portraitBottom=Portraits.metrics(w,h,s)
	assert(Layout.offerTop(w,h)+42<h-portraitBottom-portraitSize,"quick buy covers target portrait")
	local normal=Layout.attackButtons(s,nil,nil)
	assert(normal.x==Layout.AttackX and normal.y==Layout.AttackY and normal.size==Layout.AttackSize)
	assert(normal.farmY==Layout.FarmY and normal.siegeY==Layout.SiegeY and normal.side==Layout.Size)
	local itemEdge=math.huge
	for count=1,Items.Slots do
		for i=1,count do
			local x,y,size=Layout.itemSlot(w,h,i,count)
			local x0,y0=left+x*s,h-6-Layout.Height*s+y*s
			assert(size*s>=42 and y0+size*s<=h-5,"small or clipped item")
			assert(x0>Movement.diameter(w,h)*1.15,"item covers stick")
			for j=1,i-1 do
				local u,v=Layout.itemSlot(w,h,j,count)
				assert(math.max(math.abs(x-u),math.abs(y-v))>=size+4,"items overlap")
			end
			for j=1,9 do
				local u,v=Layout.mobileSlot(j)
				assert(x0+size*s<w-(u+Layout.Size/2)*s or y0>h-(v-Layout.Size/2)*s,"item covers technique")
			end
			itemEdge=math.min(itemEdge,(w-x0)/s-size)
		end
	end
	local function checkShortcuts(size:string,height:string,count:number)
		presets+=1
		local buttons=Layout.attackButtons(s,size,height)
		assert(if size=="Large" then buttons.size>normal.size and buttons.side>normal.side
			elseif size=="Small" then buttons.size<normal.size and buttons.side<=normal.side
			else buttons.size==normal.size and buttons.side==normal.side)
		assert(if height=="High" then buttons.y>normal.y elseif height=="Low" then buttons.y<normal.y else buttons.y==normal.y)
		-- Every mode has a dedicated touch target, including with two
		-- favourite slots equipped and all book markers visible.
		local targets={
			{buttons.x,buttons.y,buttons.size/2},
			{Layout.FarmX,buttons.farmY,buttons.side/2},
			{Layout.SiegeX,buttons.siegeY,buttons.side/2},
		}
		assert(buttons.farmY<buttons.y and buttons.siegeY>buttons.y)
		local cx,cy=Layout.pendingCancel(w,h)
		table.insert(targets,{(w-cx)/s,(h-cy)/s,Layout.CancelSize/(2*s)})
		for i=1,count+2 do
			local x,y=Layout.mobileSlot(i)
			table.insert(targets,{x,y,Layout.Size/2})
		end
		for i,a in targets do
			local x,y,r=a[1],a[2],a[3]
			assert(x>r and y>r and h-(y+r)*s>54,"slot clipped "..i)
			assert(2*r*s>=42)
			if i<=3 then
				assert(x+r<itemEdge,"item covers attack")
				assert((y+r)*s<portraitBottom,"attack covers enemy portraits")
			end
			if size=="Standard" and height=="Middle" and i~=1 and i~=4 and i<=11 then
				local distance=math.sqrt((x-Layout.AttackX)^2+(y-Layout.AttackY)^2)
				assert(distance>=84 and distance<=113,"uneven ring")
			end
			assert(w-(x+r)*s>right or y-r>Layout.Height+6/s,"slot overlaps inventory")
			assert(w-(x+r)*s>right+3*s or y-r>Layout.Height+41+6/s,"slot overlaps status")
			for j=1,i-1 do
				local b=targets[j]
				assert(math.max(math.abs(x-b[1]),math.abs(y-b[2]))>=r+b[3],"overlapping shortcut "..i.." / "..j)
			end
		end
		for i=1,count do
			local x,y=Layout.mobileSlot(i)
			for n=1,10 do for j=1,n do
				local dx,dy,diameter=HUD.bookMarker(j,n,Layout.DiscSize)
				local u,v,r=x-dx,y-dy,diameter/2+1
				assert(u>r and v>r and h-(v+r)*s>54,"marker clipped")
				assert(w-(u+r)*s>right or v-r>Layout.Height+6/s,"marker over inventory")
				for k,b in targets do
					if k==i+4 then continue end
					local d=if k>4 and k<=count+4 then Layout.DiscSize/2+10 else b[3]
					assert((u-b[1])^2+(v-b[2])^2>=(d+r)^2,"marker over shortcut or another marker")
				end
			end end
		end
	end
	for _,size in {"Small","Standard","Large"} do
		for _,height in {"Low","Middle","High"} do
			for count=5,7 do checkShortcuts(size,height,count) end
		end
	end
end
local branches,cancels=0,0
local function checkCancel(w:number,h:number,x:number,y:number,layout:Layout.Branch?,selfCast:boolean?)
	local scale,bar=Layout.metrics(w,h)
	local pad=Layout.CancelSize/2+3
	local cx,cy=Layout.cancel(w,h,x,y,layout)
	local distance=math.sqrt((x-cx)^2+(y-cy)^2)
	assert(distance>68+Layout.CancelSize/2 and distance<=(if selfCast then 177 else 108),"cancel inside aiming range or too far to reach")
	assert(cx>=pad and cx<=w-pad and cy>=54+pad and cy<=h-pad,"clipped cancel")
	assert(cx>=bar+Layout.Width*scale/2+pad or cy<=h-Layout.Height*scale-6-pad,"cancel over inventory")
	cancels+=1
	if not layout then return end
	for _,leaf in layout.leaves do
		assert((cx-leaf.x)^2+(cy-leaf.y)^2>=(layout.size/2+pad)^2,"cancel over technique")
		local dx,dy=leaf.x-x,leaf.y-y
		if dx==0 and dy==0 then continue end
		local t=math.clamp(((cx-x)*dx+(cy-y)*dy)/(dx*dx+dy*dy),0,1)
		assert((x+t*dx-cx)^2+(y+t*dy-cy)^2>(Layout.CancelSize/2)^2,"cancel in swipe to leaf")
	end
end
for _,screen in sizes do
	local w,h=screen[1],screen[2]
	local scale,bar=Layout.metrics(w,h)
	for slot=1,9 do
		local insetX,insetY=Layout.mobileSlot(slot)
		local x,y=w-insetX*scale,h-insetY*scale
		local px,py=Layout.pendingCancel(w,h)
		assert(math.max(math.abs(px-x),math.abs(py-y))>=scale*Layout.Size/2+Layout.CancelSize/2,"pending cancel covers skill")
		local maxChoices=if slot<=7 then 10 else 1 -- outer favourites have no fan
		for count=1,maxChoices do
			local layout=Layout.branch(w,h,x,y,count)
			for u=-1,1 do for v=-1,1 do
				checkCancel(w,h,x+u*scale*26,y+v*scale*26,if count>1 then layout else nil)
			end end
			if count==1 then continue end
			assert(#layout.leaves==count and layout.size>=42)
			assert(not Layout.hit(layout,x,y),"root covered by a leaf")
			for i,leaf in layout.leaves do
				checkCancel(w,h,leaf.x,leaf.y,nil)
				checkCancel(w,h,leaf.x,leaf.y,layout,true)
				local r=layout.size/2
				assert(leaf.x>r and leaf.x<w-r and leaf.y>=58+r and leaf.y<h-r,"clipped leaf")
				assert(leaf.x-r>Movement.diameter(w,h)*1.15,"stick overlap")
				assert(leaf.x-r>bar+Layout.Width*scale/2 or leaf.y+r<h-Layout.Height*scale-6,"leaf over inventory")
				local dx,dy=leaf.x-x,leaf.y-y
				local distance=math.sqrt(dx^2+dy^2)
				assert(not Layout.hit(layout,x+dx*67.99/distance,y+dy*67.99/distance),"fan catches full aim")
				local edge=Layout.Size*scale/2
				assert(math.max(0,math.abs(dx)-edge)^2+math.max(0,math.abs(dy)-edge)^2>68^2,"off-centre press cannot reach leaf")
				if count<=7 then assert(distance<=200,"fan too far from thumb") end
				assert(leaf.parent<i and leaf.parent>=0,"branch must lead back to root")
				assert(Layout.hit(layout,leaf.x,leaf.y)==i)
				assert(math.max(math.abs(x-leaf.x),math.abs(y-leaf.y))>=r+Layout.Size*scale/2,"touch targets overlap")
				for j=1,i-1 do
					local other=layout.leaves[j]
					assert(math.max(math.abs(other.x-leaf.x),math.abs(other.y-leaf.y))>=layout.size+4,"leaves overlap")
				end
			end
			branches+=1
		end
	end
end
print("PASS TouchLayout",#sizes,"device sizes",presets,"attack layouts",branches,"branches",cancels,"cancel placements")
