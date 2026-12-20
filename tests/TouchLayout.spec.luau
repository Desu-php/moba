--!strict
local Layout = require("../src/client/Controllers/TouchLayout")
local Movement = require("../src/client/Controllers/TouchMovement")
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
local sizes = {{568,320},{640,360},{667,375},{730,354},{750,381},{812,375},{852,393},{932,430},{1024,768},{1180,820},{1366,1024}}
for _,screen in sizes do
	local w,h=screen[1],screen[2]
	local s,center=Layout.metrics(w,h)
	local left,right=center-Layout.Width*s/2,center+Layout.Width*s/2
	assert(left>Movement.diameter(w,h)*1.15, "inventory overlaps stick")
	assert(Layout.DiscSize < Layout.Size)
	for count=5,7 do
		local buttons={{Layout.AttackX,Layout.AttackY,Layout.AttackSize}}
		local gap=2*Layout.Radius*math.sin(math.pi/count)
		for i=1,count do
			local x,y=Layout.slot(i,count)
			local nx,ny=Layout.slot(i%count+1,count)
			assert(math.abs((x-Layout.AttackX)^2+(y-Layout.AttackY)^2-Layout.Radius^2)<.001)
			assert(math.abs((nx-x)^2+(ny-y)^2-gap^2)<.001,"uneven spacing")
			table.insert(buttons,{x,y,Layout.Size})
		end
		for i,b in buttons do
			local x,y,r=b[1],b[2],b[3]/2
			assert(x-r>0 and y-r>0 and w-(x+r)*s>right and h-(y+r)*s>50)
			assert(2*r*s>=42)
			for j=1,i-1 do
				local a=buttons[j]
				assert(math.max(math.abs(x-a[1]),math.abs(y-a[2]))>=r+a[3]/2, "overlapping hit boxes "..i.." / "..j)
			end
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
	local scale=Layout.metrics(w,h)
	for total=5,7 do
		for slot=1,total do
			local dx,dy=Layout.slot(slot,total)
			local x,y=w-dx*scale,h-dy*scale
			local px,py=Layout.pendingCancel(w,h)
			assert(math.max(math.abs(px-x),math.abs(py-y))>=scale*Layout.Size/2+Layout.CancelSize/2,"pending cancel covers skill")
			for count=1,10 do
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
end
print("PASS TouchLayout",#sizes,"device sizes",branches,"branches",cancels,"cancel placements")
