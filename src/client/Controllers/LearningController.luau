--!strict
-- Older Studio test drivers may still load this controller.
local Controller = {}
function Controller.Start() end
function Controller.TryLearn(_line: string): boolean
 return false
end
return Controller
