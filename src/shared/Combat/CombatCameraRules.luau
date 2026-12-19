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

-- Presentation only. Focus is the audio/gameplay anchor, and can be far
-- outside the frame when scouting. All tests use the actual camera pose.
export type View = {frame: CFrame, x: number, y: number, nx: number, ny: number}
local cached: View? = nil
local lastFov, lastAspect = 0, 0

function Rules.view(camera: Camera?): View?
	if not camera then return nil end
	local size = camera.ViewportSize
	if size.X <= 1 or size.Y <= 1 then return nil end
	local aspect, fov, frame = size.X / size.Y, camera.FieldOfView, camera.CFrame
	local old = cached
	if old and lastAspect == aspect and lastFov == fov then
		if old.frame == frame then return old end
		cached = { frame = frame, x = old.x, y = old.y, nx = old.nx, ny = old.ny }
	else
		local y = math.tan(math.rad(fov) / 2)
		local x = y * aspect
		-- Length of each side plane's normal converts a world-space
		-- radius to the plane's unnormalised coordinates.
		cached = { frame = frame, x = x, y = y, nx = math.sqrt(1+x*x), ny = math.sqrt(1+y*y) }
		lastFov, lastAspect = fov, aspect
	end
	return cached
end

function Rules.intersects(view: View?, position: Vector3, radius: number): boolean
	if not view then return true end
	local p = view.frame:PointToObjectSpace(position)
	return p.Z <= radius and math.abs(p.X) <= radius*view.nx - p.Z*view.x
		and math.abs(p.Y) <= radius*view.ny - p.Z*view.y
end

-- Only reject when both ends are outside the same plane. A projectile
-- crossing the frame must survive even when neither endpoint is visible.
function Rules.crosses(view: View?, origin: Vector3, destination: Vector3, radius: number): boolean
	if not view then return true end
	local a, b = view.frame:PointToObjectSpace(origin), view.frame:PointToObjectSpace(destination)
	if a.Z > radius and b.Z > radius then return false end
	local ax, bx = radius*view.nx - a.Z*view.x, radius*view.nx - b.Z*view.x
	if (a.X > ax and b.X > bx) or (-a.X > ax and -b.X > bx) then return false end
	local ay, by = radius*view.ny - a.Z*view.y, radius*view.ny - b.Z*view.y
	return not ((a.Y > ay and b.Y > by) or (-a.Y > ay and -b.Y > by))
end

return Rules
