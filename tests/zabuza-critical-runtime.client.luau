--!nocheck
-- Run on the Studio client before zabuza-critical-runtime.server.luau.
assert(game:GetService("RunService"):IsStudio())
local folder=workspace.Effects.LocalCombatVFX
local expected,shown={},{}
local offsets={}
local function verify()
 task.wait(1.1)
 local ok,err=pcall(function()
  assert(#expected==#shown and #shown>=2,"extra or missing popup")
  for i,n in expected do assert(shown[i]==n.."ϟ","wrong crit label") end
  assert(offsets[#shown-1]*offsets[#shown]<0,"consecutive hits overlap")
  assert(not folder:FindFirstChild("CriticalDamage"),"leaked popup")
 end)
 script:SetAttribute("Result",if ok then "PASS" else tostring(err))
end
game.ReplicatedStorage.HeroAbility.OnClientEvent:Connect(function(msg)
 if msg.kind~="DamageFeedback" or not msg.target or msg.target.Name~="CriticalDummy" then return end
 if msg.criticalAmount then table.insert(expected,math.round(msg.criticalAmount)) end
 if msg.amount==7 and msg.criticalAmount==330 then verify() end
end)
folder.ChildAdded:Connect(function(obj)
 if obj.Name~="CriticalDamage" then return end
 task.wait(.03)
 local board=obj.BillboardGui
 local label=board.TextLabel
 if label.TextColor3.G>.35 or label.TextTransparency>.1 or not board.Enabled then return end
 table.insert(shown,label.Text)
 table.insert(offsets,board.SizeOffset.X)
 script:SetAttribute("Labels",table.concat(shown," "))
end)
