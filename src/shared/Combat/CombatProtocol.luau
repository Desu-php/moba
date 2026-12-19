--!strict

-- Match M1: (requestId, character, heading, mode, [target], roundId).
-- A cursor hint ranks legal candidates. Pin restricts the query to one hero.
-- Auto waits for a valid target before the server commits the swing.
-- Trusted or isolated attacks can omit the aim and use the body's facing.
-- CombatEvent is server -> clients only; see docs/COMBAT.md for packet fields.
export type Aim = { heading: Vector3, mode: string, target: Model? }

local function decodeAim(heading: any, mode: any, target: any): Aim?
	-- Positive bounds also reject NaN and infinity. Never accept a world origin.
	if typeof(heading) ~= "Vector3" or heading.Y ~= 0 or not (math.abs(heading.Magnitude - 1) < .001) then return nil end
	if mode ~= "Press" and mode ~= "Hold" and mode ~= "Heroes" and mode ~= "HoldHeroes" and mode ~= "Pin" and mode ~= "Auto" then return nil end
	if target ~= nil and (typeof(target) ~= "Instance" or not (target :: Instance):IsA("Model")) then return nil end
	if (mode == "Pin" or mode == "Auto") and not target then return nil end
	return { heading = heading.Unit, mode = mode, target = target }
end
export type Snapshot = {
	roundId: number?,
	character: Model, profileId: string, revision: number, mode: string,
	step: number, lastAttackAt: number, nextAttackAt: number, stunUntil: number, attackSerial: number,
}
export type Attack = { id: number, requestId: number, step: number, startedAt: number, hitAt: number, endsAt: number }
export type Event = {
	kind: string, snapshot: Snapshot?, character: Model?, requestId: number?, reason: string?,
	attack: Attack?, approachStep: Vector3?, attackId: number?, step: number?,
	hits: { { character: Model, position: Vector3 } }?, hitboxCFrame: CFrame?, hitboxSize: Vector3?,
}
return table.freeze({
	decodeAim = decodeAim,
	FolderName = "CombatRemotes",
	BasicAttackName = "BasicAttack",
	EventName = "CombatEvent",
})
