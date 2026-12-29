--!strict
-- Defense sight belongs to the detecting team. It reveals stealth and
-- brush, never a sealed, submerged or dimension-shifted body.
local Neji = require("../Abilities/NejiDefinitions")
local Visibility = {}

-- A guarded enemy stays visible but cannot be selected for a hostile cast.
function Visibility.guarded(target: Model, now: number): boolean
	return ((target:GetAttribute("ArenaShield") or 0) :: number)>now
		or ((target:GetAttribute("NejiGuardUntil") or 0) :: number)>now
		or target:GetAttribute("MadaraGuardActive")==true
end

local function unavailable(target: Model): boolean
	return target:GetAttribute("ItachiSealed")==true or target:GetAttribute("NagatoHidden")==true
		or target:GetAttribute("KakashiBuried")==true or target:GetAttribute("KakashiDimension")==true
end

local function invisible(target: Model): boolean
	return target:GetAttribute("KakashiConcealed")==true or target:GetAttribute("ItachiHidden")==true
		or not not target:GetAttribute("ZabuzaHidden") -- vanish stores its cast token
end

function Visibility.revealable(target: Model): boolean
	return (invisible(target) or target:GetAttribute("BrushHidden")==true)
		and not unavailable(target) and not target:GetAttribute("ObitoRealm")
		and not target:GetAttribute("ObitoPhase") and not target:GetAttribute("IsDestroyed")
end

local function detected(team: string?, target: Model): boolean
	return team~=nil and target:GetAttribute("RevealedTo")==team and target:GetAttribute("TeamId")~=team
		and Visibility.revealable(target)
end

function Visibility.revealed(viewer: Model, target: Model): boolean
	return detected(viewer:GetAttribute("TeamId") :: string?,target)
		and viewer:GetAttribute("RoundId")==target:GetAttribute("RoundId")
end

function Visibility.concealed(target: Model): boolean
	return invisible(target) or unavailable(target)
end

function Visibility.hidden(viewer: Model?, target: Model): boolean
	if not Visibility.concealed(target) and not (target:GetAttribute("BrushHidden") and not Neji.sees(viewer,target)) then
		return false
	end
	return not viewer or not Visibility.revealed(viewer,target)
end

-- A friendly silhouette never grants a combat lock.
function Visibility.presentation(viewer: Model?, team: string?, target: Model): number
	if target:GetAttribute("ItachiSealed") or target:GetAttribute("KakashiDimension")
		or (viewer and viewer:GetAttribute("ObitoRealm") ~= target:GetAttribute("ObitoRealm")) then
		return 1
	end
	local friendly = viewer == target or (team ~= nil and target:GetAttribute("TeamId") == team)
	if not friendly and detected(team,target) and (not viewer or viewer:GetAttribute("RoundId")==target:GetAttribute("RoundId")) then
		return 0
	end
	if Visibility.concealed(target) then return if friendly then .52 else 1 end
	if not friendly and target:GetAttribute("BrushHidden") and not Neji.sees(viewer,target) then return 1 end
	return 0
end
return table.freeze(Visibility)
