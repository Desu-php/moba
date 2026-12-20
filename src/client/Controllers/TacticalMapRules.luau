--!strict
-- Coordinates are fractions of the square, with +v going down the screen.
-- Keep one scale for both axes, even for the narrow single-lane arena.
local Rules = {}
export type Plot = {cos: number, sin: number, span: number}

function Rules.plot(width: number, depth: number, yaw: number, reverse: boolean): Plot
	local angle = math.rad(yaw) + (if reverse then math.pi else 0)
	local c, s = math.cos(angle), math.sin(angle)
	local horizontal = width * math.abs(c) + depth * math.abs(s)
	local vertical = width * math.abs(s) + depth * math.abs(c)
	return {cos=c, sin=s, span=math.max(horizontal,vertical,1)}
end

function Rules.project(plot: Plot, x: number, z: number): (number, number)
	return .5 + (x*plot.cos - z*plot.sin)/plot.span, .5 + (x*plot.sin + z*plot.cos)/plot.span
end

function Rules.unproject(plot: Plot, u: number, v: number): (number, number)
	local dx = math.clamp(u - .5, -.5, .5)*plot.span
	local dy = math.clamp(v - .5, -.5, .5)*plot.span
	return dx*plot.cos + dy*plot.sin, dy*plot.cos - dx*plot.sin
end

function Rules.size(width: number, height: number, touch: boolean): number
	-- Even if the score moves to the second row, keep the map above the stick.
	local side = if touch then math.min(width*.17,height*.29,height*.63-94,160)
		else math.min(width*.18,height*.26,200)
	return math.max(1,math.floor(side))
end

return table.freeze(Rules)
