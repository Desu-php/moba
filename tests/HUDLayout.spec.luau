--!strict
local Layout=require("../src/client/Controllers/HUDLayout")
local checks=0
local context=""
local function check(ok:boolean,message:string)
 assert(ok,context.." "..message)
 checks+=1
end
local viewports={
 {640,360},{800,600},{960,960},{1024,768},{1280,720},{1366,768},
 {1920,1080},{2560,1080},{3440,1440},{3840,2160},
}
local badgeHeight,barTop=13,77
local panels={{Layout.ConsoleHeight,111},{Layout.FoxHeight,128}}
check(Layout.FoxHeight>Layout.ConsoleHeight,"Kurama adds room for a third bar")
check(Layout.consoleWidth(0)==Layout.ConsoleWidth,"empty panel retains its minimum width")

for _,viewport in viewports do
 local w,h=viewport[1],viewport[2]
 context=string.format("%dx%d",w,h)
 local topScale=Layout.scale(w,h)
 check(topScale==math.min(h/1080,(w-240)/Layout.TopWidth),"roster keeps its independent scale")
 check(Layout.TopWidth*topScale<=w-240+.001,"roster clears corner controls")

 for count=0,8 do
  context=string.format("%dx%d, %d visible skills",w,h,count)
  local width=Layout.consoleWidth(count)
  local scale=Layout.panelScale(w,h,width)
  local inventory=width-Layout.InventoryInset
  local barRight=inventory-Layout.InventoryGap
  local row=math.max(0,count*Layout.SkillSize+(count-1)*(Layout.SkillStep-Layout.SkillSize))
  check(width>=Layout.ConsoleWidth and barRight-Layout.SkillLeft>=row,"skill row fits between side panels")
  check(width==Layout.ConsoleWidth or barRight-Layout.SkillLeft==row,"no unused slots after a form change")
  check(scale>0 and (w-width*scale)/2>=119*scale+12-.001,"centered panel leaves both buff margins")
  for _,panel in panels do
   local height,barEnd=panel[1],panel[2]
   check(height-barEnd>=3,"last resource bar clears the lower border")
   check(height*scale<=h*.15,"console leaves the playfield clear")
   check((height+Layout.DeckHeight)*scale+Layout.TopHeight*topScale<h,"deck fits above the resource bars")
  end

  local first,previousRight=0,0
  for i=1,count do
   local x,y,size,height=Layout.skill(i,count)
   check(size==56 and height==size and y==3,"square skills align at the top of the console")
   check(size*scale>=21,"skill icons remain readable")
   check((barTop-y-height-badgeHeight)*scale>=1.5,"key badges clear health bar")
   if i==1 then
    first=x
    check(x>=Layout.SkillLeft,"first skill clears stats")
   else
    check((x-previousRight)*scale>=3.5,"visible spacing between skills")
   end
   previousRight=x+size
  end
  if count>0 then
   check(first+previousRight==width,"skill row centered for odd and even counts")
   check((inventory-previousRight)*scale>=4,"last skill clears inventory")
  end

  local item=Layout.ItemSize
  check(item*scale>=14,"inventory icons remain readable")
  for i=1,6 do
   local dx,y=Layout.itemOffset(i)
   local x=width+dx
   check(x>=inventory and x+item<=width-8 and y>=4 and y+item<=84,"item clears panel edges and gold")
   if (i-1)%3~=0 then
    local prevX,prevY=Layout.itemOffset(i-1)
    check(y==prevY and (dx-prevX-item)*scale>=1.5,"three separated items per row")
   end
   if i>3 then
    local aboveX,aboveY=Layout.itemOffset(i-3)
    check(dx==aboveX and (y-aboveY-item)*scale>=1.5,"two aligned inventory rows")
   end
  end
 end
end
context="Ultrawide"
check(Layout.scale(2560,1080)==Layout.scale(1920,1080),"roster does not stretch")
local widest=Layout.consoleWidth(8)
check(Layout.panelScale(2560,1080,widest)==Layout.panelScale(1920,1080,widest),"skill panel does not stretch")
print("HUD layout PASS: "..checks.." checks")
