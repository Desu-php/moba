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
local sizes = {{568,320},{640,360},{667,375},{730,354},{812,375},{852,393},{932,430},{1024,768},{1180,820},{1366,1024}}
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
for n=1,10 do
	for index=1,n do
		for steps=-12,12 do
			local travel=steps*25+math.sign(steps)*12
			local choice,spent=Layout.select(index,n,travel,25)
			assert(choice==1+(index-1+steps)%n and spent==steps*25)
			assert(Layout.select(choice,n,travel-spent,25)==choice)
			assert(Layout.select(choice,n,-spent,25)==index)
		end
	end
end
print("PASS TouchLayout",#sizes,"device sizes and 1375 selection paths")
