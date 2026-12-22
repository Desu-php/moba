--!strict
-- Pose the baked shapes in the existing spell update. The leading edge of a
-- phoenix follows the server segment; only its wake stretches and rolls.
local Phoenix = {}
type Shot = {start: CFrame, delta: Vector3, distance: number, fan: boolean, phase: number}
local skyDistance = 32

local function smooth(t: number): number
 t = math.clamp(t, 0, 1)
 return t * t * (3 - 2 * t)
end

function Phoenix.launch(origin: Vector3, finish: Vector3, fan: boolean, serial: number?): Shot
 local delta = finish - origin
 local dir = if delta.Magnitude > .001 then delta.Unit else -Vector3.zAxis
 -- Concurrent blades share a launch time but not a rotating flame cel.
 return {start=CFrame.lookAlong(origin,dir), delta=delta, distance=delta.Magnitude, fan=fan, phase=((serial or 0)*.137)%1}
end

function Phoenix.fly(shot: Shot, progress: number, age: number): (CFrame, Vector3, number, number)
 local frame = shot.start + shot.delta * progress
 local clock = age + shot.phase
 local spread = .24 + .76 * smooth(age / .11)
 if shot.fan then
  -- A blade tumbles in the plane of the fan, with a slight bank to show its edge.
  local size = 2.68 * spread
  return frame * CFrame.Angles(.15, 0, .19 * math.cos(clock * 9)) * CFrame.Angles(0, clock * 17, 0),
   Vector3.new(size, size * .31, size), 0, clock
 end
 local width = spread * (2.77 + .18 * math.sin(clock * 15))
 local length = spread * (6.35 + .45 * math.cos(clock * 13))
 return frame * CFrame.new(0, 0, length * .22), Vector3.new(width, width, length), 0, clock
end

-- The Jet anchor sits at its trailing end. Clip its length against the
-- distance travelled so a fresh shot never draws behind the caster.
local function wake(start: CFrame, distance: number, length: number, thickness: number, clock: number, fade: number): (CFrame, Vector3, number, number)
 local extent = math.min(distance, length * (1 + .075 * math.sin(clock * 14)))
 local width = thickness * (1 + .13 * math.cos(clock * 16))
 return start * CFrame.new(0, 0, extent * .5 - distance), Vector3.new(width, width, extent),
  if extent < .03 then 1 else fade, clock
end

function Phoenix.trail(shot: Shot, progress: number, age: number): (CFrame, Vector3, number, number)
 -- A spinning blade must not rotate its own trail. Use the fixed launch axis.
 local growth = smooth(age / (if shot.fan then .39 else .24))
 local length = if shot.fan then 7.35 else 9.1
 local distance = math.max(0, shot.distance * progress - (if shot.fan then 0 else 1.2))
 return wake(shot.start, distance, length * growth, (if shot.fan then 1.75 else 2.52) * growth,
  age + shot.phase + .25, .055 + .945 * smooth((progress - .9) * 10))
end

function Phoenix.burst(point: Vector3, t: number, fan: boolean, age: number): (CFrame, Vector3, number, number)
 local size = if fan then 3.5 else 4.5
 local width = size * (.15 + .85 * (1 - (1 - t)^5))
 local rise = size * (.16 + .84 * math.sin(math.pi * t^.64))
 local center = point + Vector3.yAxis * (size * .38 * t)
 return CFrame.new(center) * CFrame.Angles(0, t * 1.3, 0), Vector3.new(width, rise, width), t^1.45, age
end

-- Each dragon starts at the moving caster's mouth. Freeze its frame at launch
-- so a turn during the next breath cannot move a shot already in the sky.
function Phoenix.skyFrame(head: Vector3, forward: Vector3, index: number, camera: CFrame?): CFrame
 local flat = forward * Vector3.new(1, 0, 1)
 local aim = if flat.Magnitude > .01 then flat.Unit else -Vector3.zAxis
 local side = aim:Cross(Vector3.yAxis)
 local dir = (Vector3.yAxis * .92 + aim * (if index%2==0 then .48 else .36) + side * ((index - 2.5) * .09)).Unit
 -- Looking nearly down the path makes an ascending dragon read as a dot.
 -- Bank this non-damaging flight once at takeoff, never when the camera pans.
 -- Derive the bank from the centreline, so consecutive shots always lean
 -- into the same cloud even when their small lateral offsets change sign.
 local center = (Vector3.yAxis * .92 + aim * .42).Unit
 if camera and math.abs(center:Dot(camera.LookVector)) > .87 then
  local right = camera.RightVector
  dir = (dir + right * (if center:Dot(right) >= 0 then .57 else -.57)).Unit
 end
 return CFrame.lookAlong(head + dir * .65, dir)
end

function Phoenix.skyFlight(start: CFrame, t: number, age: number): (CFrame, Vector3, number, number)
 local bloom = .1 + .9 * smooth(t * 5)
 local length = 9 * bloom
 local twist = math.sin(t * 7) * .18
 local frame = start * CFrame.new(0, 0, length * .36 - t * skyDistance) * CFrame.Angles(0, 0, twist)
 return frame, Vector3.new(4.3 * bloom, 3.9 * bloom, length), smooth((t - .8) * 5), age
end

function Phoenix.skyTrail(start: CFrame, t: number, age: number): (CFrame, Vector3, number, number)
 local bloom = smooth(t * 4)
 return wake(start, math.max(0, t * skyDistance - 5 * bloom), 14 * bloom, 3.8 * bloom, age, smooth((t - .77) / .23))
end

function Phoenix.cloud(start: CFrame, index: number, age: number, remaining: number): (CFrame, Vector3, number, number)
 local growth = smooth((age - .62) / .81) * smooth(remaining / .35)
 local angle = index * 5 + age * .17
 local center = start.Position + start.LookVector * skyDistance
 local drift = Vector3.new(math.cos(angle) * 7 + age * .5, math.sin(angle) * 1.15, math.sin(angle) * 3)
 local width = (11 + math.cos(age * 3 + index)) * growth
 return CFrame.new(center + drift), Vector3.new(width, width * .48, width), 1 - growth * .78, age + index * .15
end

return Phoenix
