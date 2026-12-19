--!strict
local atlas=require(script.Parent.AbilityIconAtlas).new(require(script.Parent.GuyIconData),12)
local function draw(parent:GuiObject,id:string)
 atlas.draw(parent,if id=="GuySix" then "GuyGate" else id)
end
return {draw=draw}
