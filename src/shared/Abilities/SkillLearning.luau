--!strict
-- Initial point/+1 per level follow documented native defaults. Clone unlock is MVP policy.
export type Profile = { Level: number, SkillPoints: number, Learned: { [string]: number } }
local RankPolicy = require("./NarutoRankPolicy")
local Sasuke=require("./SasukeDefinitions")
local SasukeRules=require("./SasukeRules")
local Nagato=require("./NagatoDefinitions")
local Kakashi=require("./KakashiDefinitions")
local Learning = {}
function Learning.order(heroId:string?):{string} return if heroId=="Kakashi" then Kakashi.LearningOrder elseif heroId=="Nagato" then Nagato.LearningOrder elseif heroId=="Sasuke" then Sasuke.LearningOrder else Learning.Order end
Learning.NativePolicy = table.freeze({ CloneFirstLevel=1, CloneFirstLevelStatus="CallerSelectedNativeBoundary" })
Learning.Order = table.freeze({ "Rasengan", "ShadowClones", "Gamakichi", "SageMode", "KCM" })
local lines: { [string]: { max: number, runtime: number, levels: { number } } } = {
	Rasengan = { max=3, runtime=3, levels={4,11,18} },
	ShadowClones = { max=4, runtime=4, levels={1,5,9,13} }, -- Provisional initial unlock; inherited native field unresolved.
	Gamakichi = { max=10, runtime=10, levels={1,3,5,7,9,11,13,15,17,19} }, -- Provisional AOsf first-level policy.
	SageMode = { max=3, runtime=3, levels={6,10,14} },
	KCM = { max=2, runtime=2, levels={13,20} },
}
function Learning.reason(profile: Profile, id: string, heroId:string?): string?
	if heroId=="Kakashi" or heroId=="Nagato" then
		local levels=if heroId=="Kakashi" then Kakashi.Levels[id] else Nagato.Levels[id]
		if not levels then return "UnknownAbility" end
		local required=levels[(profile.Learned[id] or 0)+1]
		if not required then return "MaxRank" end
		if profile.Level<required then return "Level" end
		return if profile.SkillPoints>0 then nil else "NoPoints"
	end
	if heroId=="Sasuke" then return SasukeRules.rankReason(profile.Level,profile.SkillPoints,profile.Learned[id] or 0,id) end
	local line = lines[id]; if not line then return "UnknownAbility" end
	local rank = profile.Learned[id] or 0
	if rank >= line.max then return "MaxRank" end
	if rank >= line.runtime then return "NotImplemented" end
	if id=="Rasengan" or id=="ShadowClones" then
        local plan,reason=RankPolicy.purchasePlan(profile,id,rank+1,Learning.NativePolicy.CloneFirstLevel)
        return if plan then nil else reason
    end
    local required = line.levels[rank+1]; if not required then return "SourceUnknown" end
	if profile.Level < required then return "Level" end
	if profile.SkillPoints <= 0 then return "NoPoints" end
	return nil
end
function Learning.learn(profile: Profile, id: string, heroId:string?): (boolean, string)
	local reason = Learning.reason(profile,id,heroId); if reason then return false,reason end
	profile.SkillPoints -= 1; profile.Learned[id] = (profile.Learned[id] or 0)+1
	return true,"Learned"
end
return Learning
