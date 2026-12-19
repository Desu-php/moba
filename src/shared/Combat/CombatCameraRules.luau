--!strict
local Rules = {}

function Rules.alpha(rate: number, dt: number): number
	if rate <= 0 then return 1 end
	return 1 - math.exp(-rate * math.max(0, dt))
end

function Rules.move(x: number, z: number): (number, number)
	local length = math.sqrt(x * x + z * z)
	if length > 1 then return x / length, z / length end
	return x, z
end

function Rules.canControl(focused: boolean, menu: boolean, text: boolean, modal: boolean): boolean
	return focused and not (menu or text or modal)
end

-- Transform normalized screen axes into the horizontal plane. Camera pitch
-- never affects walking speed, including diagonals and the mirrored side.
function Rules.worldMove(x: number, z: number, yaw: number): (number, number)
	x, z = Rules.move(x, z)
	local cos, sin = math.cos(yaw), math.sin(yaw)
	return x*cos + z*sin, z*cos - x*sin
end

-- Offset along the camera's up axis to leave room for the lower HUD.
function Rules.lift(distance: number, fov: number, screenY: number): number
	return (1 - 2 * screenY) * distance * math.tan(math.rad(fov) / 2)
end

function Rules.planeDistance(originY: number, directionY: number, planeY: number): number?
	if directionY >= -1e-4 then return nil end
	local t = (planeY - originY) / directionY
	return if t >= 0 and t < math.huge then t else nil
end

return Rules
