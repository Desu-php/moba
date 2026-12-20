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

for _,touch in {true,false} do
 for _,w in {320,375,420,480,512,568,600,640,667,720,815,896,1024,1280,1920,3840} do
  local h=math.round(w*.56)
  for side=0,5 do
   context=string.format("Roster %dx%d, touch %s, %dv%d",w,h,tostring(touch),side,side)
   local strip=Layout.matchStrip(w,h,touch,side)
   check(strip.width==4*strip.score+2*side*strip.step,"only occupied ranks take space")
   check(strip.score>=24 and strip.height>=24,"clock and scores remain legible")
   check(strip.step-2<=strip.height and strip.step>=10,"portraits remain visible in one row")
   if w>=480 then check(strip.step>=18,"readable portrait timers") end
   if strip.y<56 then
    local right=if touch then 166 elseif w<850 then 120 else 172
    check(strip.x>=180 and strip.x+strip.width<=w-right,"clear Roblox controls and wallet")
   else
    check(strip.x>=4 and strip.x+strip.width<=w-120,"clear quick-buy cards below the top bar")
   end
   if w>=640 then check(strip.y==4,"no second row on ordinary screens") end
  end
 end
end

for _,viewport in viewports do
 local w,h=viewport[1],viewport[2]
 context=string.format("%dx%d",w,h)
 local strip=Layout.matchStrip(w,h,false,5)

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
   local bookTop=h-8-(height+Layout.DeckGap+Layout.DeckHeight)*scale
   check(Layout.DeckGap*scale>=3,"book clears the primary seals")
   check(bookTop-(10+44)*scale>strip.y+strip.height,"book and item or targeting prompt fit below the roster")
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

-- The full Sage + KCM menu has nine spells including C. The heading may
-- change while the same spells are selected, without moving their hit boxes.
local titles={"Катон","РАСЕНГАНЫ  ·  Автоподготовка","КУРАМА  ·  H → ЛКМ для Бомбы хвостатого",string.rep("Ж",100)}
local buttonHeight,captionWidth=68,60
for count=1,9 do
 local centers:{number}={}
 local previousWidth=0
 for _,title in titles do
  local length=utf8.len(title) or error("Invalid UTF-8 in test heading")
  context=string.format("Spellbook %d keys, %d characters",count,length)
  local width=Layout.bookWidth(count,length)
  check(width>=previousWidth,"longer heading never narrows the book")
  check(width-40>=math.min(296,length*8),"heading fits between the two seals until text scaling is needed")
  check(width<=math.max(336,count*Layout.DeckStep+14),"long titles do not stretch a short book indefinitely")
  previousWidth=width
  local firstX,firstY=Layout.bookSlot(1,count,width)
  local right=0
  for index=1,count do
   local x,y=Layout.bookSlot(index,count,width)
   check(x>=right and Layout.DeckStep>=captionWidth,"hit boxes and captions do not overlap")
   check(y==firstY and y>=20 and y+buttonHeight<=Layout.DeckHeight,"one row clears the heading and lower edge")
   local center=x+Layout.DeckStep/2-width/2
   if centers[index] then check(center==centers[index],"changing the title keeps the key under the cursor") end
   centers[index]=center
   right=x+Layout.DeckStep
  end
  check(firstX>=7 and firstX==width-right,"row is centered with equal side padding")
  for _,viewport in viewports do
   local w,h=viewport[1],viewport[2]
   local scale=Layout.panelScale(w,h,Layout.consoleWidth(1))
   check(width*scale<=w-24,"even on the narrowest primary panel the book fits the viewport")
   check(Layout.DeckStep*scale>=23,"scaled hotkeys retain a clickable area")
  end
 end
end
check(Layout.bookWidth(1,5)<Layout.bookWidth(1,39),"a short title with one spell stays compact")
-- Include the one-pixel rim, the rank and the desktop hotkey. Even two
-- adjacent large books must fit inside their own columns.
for _,diameter in {Layout.SkillSize,require("../src/client/Controllers/TouchLayout").DiscSize} do
 local compact=diameter<Layout.SkillSize
 for count=1,9 do
  context=string.format("Book markers %d px, %d spells",diameter,count)
  local wide=count>4
  local rankX=if compact then (if wide then 18.5 else 36) else (if wide then 41 else 39)
  local rankY=if compact then (if wide then 41 else 2) else (if wide then 54 else 0)
  for i=1,count do
   local x,y,size=Layout.bookMarker(i,count,diameter)
   local radius=size/2+1
   check(size>=11 and math.abs(x)+radius<Layout.SkillStep/2,"marker fits its column")
   check(y-radius>=-Layout.SkillSize/2-Layout.DeckGap,"marker clears open deck")
   local dx=x+28-math.clamp(x+28,rankX,rankX+(if compact then 19 else 22))
   local dy=y+28-math.clamp(y+28,rankY,rankY+(if compact then 15 else 16))
   check(dx*dx+dy*dy>=radius^2,"marker clears rank")
   if not compact then check(x*x+(y-29)^2>=(radius+12.5)^2,"marker clears key") end
   if count<=3 then check(x<0 and y<0,"short arc stays on upper left") end
   for j=1,i-1 do
    local px,py,previousSize=Layout.bookMarker(j,count,diameter)
    check((px-x)^2+(py-y)^2>=(radius+previousSize/2+1)^2,"timers do not overlap")
   end
  end
 end
end
context="Ultrawide"
check(Layout.matchStrip(2560,1080,false,5).width==Layout.matchStrip(1920,1080,false,5).width,"roster does not stretch")
local widest=Layout.consoleWidth(8)
check(Layout.panelScale(2560,1080,widest)==Layout.panelScale(1920,1080,widest),"skill panel does not stretch")
print("HUD layout PASS: "..checks.." checks")
