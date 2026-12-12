--!strict
local Layout=require("../src/client/Controllers/HUDLayout")
local count=0
local function check(ok: boolean,message: string) assert(ok,message); count+=1 end
for _,viewport in {{1280,720},{1920,1080},{2560,1080},{3440,1440},{1366,768}} do
 local w,h=viewport[1],viewport[2]; local s=Layout.scale(w,h)
 check((Layout.ConsoleHeight+398)*s<h,"technique catalog fits above the main console")
 check(760*s<w-32,"catalog fits width")
 check(Layout.DeckHeight>=80,"quick deck has its own message-free band")
 check(Layout.ConsoleWidth*s<w-32,"console fits viewport")
 check(Layout.TopWidth*s<w-240,"roster clears corner core controls")
 check(math.abs(Layout.ConsoleHeight*s/h-164/1080)<.0001,"console uses stable height ratio")
 check(math.abs(60*s/h-60/1080)<.0001,"primary icons retain height ratio")
 local left=(w-Layout.ConsoleWidth*s)/2
 check(left>0 and left+Layout.ConsoleWidth*s<w,"console centered within viewport")
end
check(Layout.scale(2560,1080)==Layout.scale(1920,1080),"ultrawide does not stretch HUD")
for _,last in {0,5,6,7,8,6} do
 local width=Layout.consoleWidth(last)
 local inventory=width-Layout.InventoryInset
 local barEnd=inventory-Layout.InventoryGap
 if last<=6 then check(width==900 and inventory==704,"normal panel restores original positions") end
 local right=Layout.SkillLeft
 for i=1,last do
  local x,y,w,h=Layout.skill(i)
  check(x>=right and y+h<=124,"skill clears previous skill and health bar")
  right=x+w
 end
 check(right<=barEnd and inventory-right>=14,"last visible key clears items even with locked earlier keys")
 for i=1,6 do
  local dx,y=Layout.itemOffset(i)
  local x=width+dx
  check(x>=inventory and x+58<=width-10 and y>=22 and y+48<=128,"inventory fits between title and gold")
 end
 for _,viewport in {{640,360},{1024,768},{1280,720},{1920,1080},{2560,1080}} do
  local w,h=viewport[1],viewport[2]
  local s=Layout.scale(w,h,width)
  check(s>0 and width*s<=w-32,"expanded panel stays on screen")
  check((inventory-right)*s>=4,"visible gap after scaling")
 end
end
print("HUD layout PASS: "..count.." checks")
