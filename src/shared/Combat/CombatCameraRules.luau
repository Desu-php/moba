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

-- Pan gradually when approaching a screen edge. Ignore the pointer outside
-- the viewport, e.g. on a second monitor or in another Studio panel.
function Rules.edgePan(x: number, y: number, width: number, height: number, margin: number): (number, number)
	if x < 0 or y < 0 or x >= width or y >= height or margin <= 0 then return 0, 0 end
	local band = math.min(margin, width/2, height/2)
	local function axis(p: number, size: number): number
		return (math.max(0, p+1-size+band) - math.max(0, band-p)) / band
	end
	return Rules.move(axis(x, width), axis(y, height))
end

function Rules.travelStep(speed: number, distance: number, normal: number, dt: number): number
	-- A single stalled frame should never carry the camera across the arena.
	return speed * distance / normal * math.clamp(dt, 0, .1)
end

-- Dragging the terrain to the right moves the lens to the left. Scale by
-- the footprint at the centre of the screen, including pitch foreshortening.
function Rules.panDelta(dx: number, dy: number, height: number, distance: number,
	fov: number, pitch: number, gain: number): (number, number)
	if height < 2 then return 0, 0 end
	local studs = -2 * distance * math.tan(math.rad(fov) * .5) * gain / height
	return dx * studs, dy * studs / math.max(.1, math.sin(math.rad(pitch)))
end

-- Once a drag starts it can never turn back into a tap, even if a finger
-- returns to its starting position before release.
function Rules.dragging(previous: boolean, dx: number, dy: number, threshold: number): boolean
	return previous or dx*dx + dy*dy >= threshold*threshold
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
