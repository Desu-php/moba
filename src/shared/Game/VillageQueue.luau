--!strict
-- Evaluate the server's actual root position. Menus never supply a mode or size.
local Queue = {}
function Queue.inside(dx: number, y: number, dz: number, radius: number): boolean
	return y >= 0 and y <= 9 and dx*dx + dz*dz <= radius*radius
end

function Queue.canLeave(status: unknown): boolean
	return status == "Searching" or status == "Retry"
end
return table.freeze(Queue)
