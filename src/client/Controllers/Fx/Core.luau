--!strict
-- Shared client effect runtime: one render step, pooled parts and a part budget.
local RunService = game:GetService("RunService")
local Rules = require(game.ReplicatedStorage.Shared.Combat.CombatCameraRules)

local Core = {}
Core.MaxParts = 600

export type Scope = { part: (self: Scope, name: string, decorative: boolean?, template: BasePart?) -> BasePart? }
type Effect = { owner: Instance, at: number, duration: number, update: (number, Scope) -> (), parts: { [string]: BasePart }, scope: Scope? }

local live: { [Effect]: true } = {}
local pool: { Part } = {}
-- Clones of a template (a mesh) are pooled apart from plain parts.
local copies: { [BasePart]: { BasePart } } = {}
local source: { [BasePart]: BasePart } = {}
local used = 0
local spare = 0
local folder: Folder? = nil

local function container(): Folder
	if folder and folder.Parent then return folder end
	local created = Instance.new("Folder")
	created.Name = "AbilityFx"
	created.Parent = workspace
	folder = created
	return created
end

local function take(name: string): Part
	local part = table.remove(pool)
	if not part then
		part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
	else
		spare -= 1
	end
	local ready = part :: Part
	ready.Name = name
	ready.Shape = Enum.PartType.Block
	ready.Transparency = 0
	ready.Parent = container()
	used += 1
	return ready
end

local function copy(name: string, template: BasePart): BasePart
	local free = copies[template]
	local part = if free then table.remove(free) else nil
	if not part then
		part = template:Clone()
		source[part :: BasePart] = template
	else
		spare -= 1
	end
	local ready = part :: BasePart
	ready.Name = name
	ready.Transparency = 0
	ready.Parent = container()
	used += 1
	return ready
end

local function release(effect: Effect)
	if not live[effect] then return end
	live[effect] = nil
	for _, part in effect.parts do
		part.Parent = nil
		used -= 1
		-- Required telegraphs can exceed the decorative budget. Do not
		-- keep a match's high-water mark across all template pools.
		if spare >= Core.MaxParts then
			source[part] = nil
			part:Destroy()
			continue
		end
		spare += 1
		local template = source[part]
		if template then
			copies[template] = copies[template] or {}
			table.insert(copies[template], part)
		else
			table.insert(pool, part :: Part)
		end
	end
	table.clear(effect.parts)
end

local function step(effect: Effect, now: number)
	local age = now - effect.at
	if effect.owner.Parent == nil or age >= effect.duration then
		release(effect)
	else
		effect.update(math.max(0, age), effect.scope :: Scope)
	end
end

function Core.count(): number
	return used
end

function Core.visible(position: Vector3, radius: number): boolean
	return Rules.intersects(Rules.view(workspace.CurrentCamera), position, radius)
end

-- `at` is the replicated cast time, so a late observer joins at the current phase.
-- A scope returns the same part for the same name; decorative parts may be refused.
function Core.play(owner: Instance, at: number, duration: number, update: (number, Scope) -> ())
	local effect: Effect = { owner = owner, at = at, duration = duration, update = update, parts = {} }
	local scope = {}
	function scope.part(_: any, name: string, decorative: boolean?, template: BasePart?): BasePart?
		local part = effect.parts[name]
		if part then return part end
		if decorative and used >= Core.MaxParts then return nil end
		local created: BasePart = if template then copy(name, template) else take(name)
		effect.parts[name] = created
		return created
	end
	effect.scope = scope :: any
	live[effect] = true
end

function Core.cancel(owner: Instance)
	for effect in live do
		if effect.owner == owner then release(effect) end
	end
end

RunService.RenderStepped:Connect(function()
	if next(live) == nil then return end
	local now = workspace:GetServerTimeNow()
	for effect in live do step(effect, now) end
end)

return Core
