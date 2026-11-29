--!nocheck
assert(game:GetService("RunService"):IsStudio())
local p=game.Players.LocalPlayer;local C=require(p.PlayerScripts.Client.Controllers.AbilityController)
repeat task.wait(.1) until workspace:GetAttribute("QuickRasenganServerReady")
local remote=game.ReplicatedStorage.QuickRasenganQA
local count=0
local function check(name,ok) assert(ok,name.." / "..C.GetMessage());count+=1;workspace:SetAttribute("QuickRasenganQACount",count) end
local function waitFor(fn)
 local untilAt=os.clock()+5;repeat if fn() then return end;task.wait(.03) until os.clock()>untilAt;error("Timeout: "..C.GetMessage())
end
local function reset(mode,mana,cooldown)
 task.wait(1.7);remote:InvokeServer(mode,mana,cooldown);C.ClearCooldownCorrections()
 local g=p.PlayerGui:FindFirstChild("HeroSelection");if g then g.Frame.Visible=false end;p:SetAttribute("HeroSelectionOpen",false)
 return p.Character
end
local ok,err=xpcall(function()
 local m=reset("Ordinary");local before=m:GetAttribute("NarutoCastId");local mana=m:GetAttribute("Mana")
 check("Q quick press",C.QuickCast("Rasengan"));check("immediate X supersedes Q",C.QuickCast("Rasenshuriken"))
 waitFor(function()return m:GetAttribute("RasenganVariant")=="Rasenshuriken" and m:GetAttribute("RasenganPhase")=="Holding" end)
 check("one base charge",m:GetAttribute("NarutoCastId")==before+1)
 check("ordinary full cost300",mana-m:GetAttribute("Mana")>290 and mana-m:GetAttribute("Mana")<=301)
 check("no menu needed",p:GetAttribute("AbilityFamily")==nil)
 mana=m:GetAttribute("Mana");check("repeat X ignored",C.QuickCast("Rasenshuriken"));task.wait(.5);check("repeat costs nothing",m:GetAttribute("Mana")>=mana)
 m=reset("Ordinary",100);before=m:GetAttribute("NarutoCastId");check("preflight rejects total cost",not C.QuickCast("Rasenshuriken"));task.wait(.5)
 check("insufficient mana creates no base charge",m:GetAttribute("NarutoCastId")==before and m:GetAttribute("RasenganHeld")~=true)
 m=reset("Ordinary",nil,true);before=m:GetAttribute("NarutoCastId");check("preflight rejects later cooldown",not C.QuickCast("Rasenshuriken"));task.wait(.4);check("cooldown consumes no Q",m:GetAttribute("NarutoCastId")==before)
 m=reset("Sage");mana=m:GetAttribute("Mana");check("one press Sage X",C.QuickCast("Rasenshuriken"))
 waitFor(function()return m:GetAttribute("RasenganVariant")=="Rasenshuriken" and m:GetAttribute("RasenganPhase")=="Holding" end)
 check("Sage automatic book choice",true);check("Sage full cost500",mana-m:GetAttribute("Mana")>489 and mana-m:GetAttribute("Mana")<=501)
 m=reset("Sage");mana=m:GetAttribute("Mana");check("one press pair",C.QuickCast("RasenRenShuriken"))
 waitFor(function()return m:GetAttribute("RasenganVariant")=="RasenRenShuriken" and m:GetAttribute("RasenganPhase")=="Holding" end)
 check("pair full cost800",mana-m:GetAttribute("Mana")>789 and mana-m:GetAttribute("Mana")<=801)
 m=reset("Sage",600);before=m:GetAttribute("NarutoCastId");check("pair checks full chain cost",not C.QuickCast("RasenRenShuriken"));task.wait(.4);check("pair rejection no partial purchase",m:GetAttribute("NarutoCastId")==before)
 m=reset("Sage");check("single Z",C.QuickCast("Odama"));waitFor(function()return m:GetAttribute("RasenganVariant")=="Odama" and m:GetAttribute("RasenganPhase")=="Holding" end);check("Z prepares Odama",true)
 m=reset("Sage");check("Q separate",C.QuickCast("Rasengan"));task.wait(.05);check("X during acknowledgement",C.QuickCast("Rasenshuriken"));waitFor(function()return m:GetAttribute("RasenganVariant")=="Rasenshuriken" and m:GetAttribute("RasenganPhase")=="Holding" end);check("Q X tolerates pending request",true)
end,debug.traceback)
workspace:SetAttribute("QuickRasenganQA",if ok then "PASS" else "FAIL");workspace:SetAttribute("QuickRasenganQAError",if ok then "" else tostring(err))
if not ok then warn(err) end
