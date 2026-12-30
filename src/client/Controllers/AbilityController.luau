--!strict
local Arena=require(game:GetService("ReplicatedStorage").Shared.Game.ArenaRules)
local Itachi=require(game:GetService("ReplicatedStorage").Shared.Abilities.ItachiDefinitions)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Zabuza=require(game:GetService("ReplicatedStorage").Shared.Abilities.ZabuzaDefinitions)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.AbilityConfig)
local Guy=require(Shared.Abilities.GuyDefinitions)
local Madara=require(Shared.Abilities.MadaraDefinitions)
local Obito=require(Shared.Abilities.ObitoDefinitions)
local Kakashi=require(Shared.Abilities.KakashiDefinitions)
local Nagato=require(Shared.Abilities.NagatoDefinitions)
local Sasuke=require(Shared.Abilities.SasukeDefinitions)
local SasukeRules=require(Shared.Abilities.SasukeRules)
local Kit=require(Shared.Abilities.SimpleAbilityKit)
local VFX = require(script.Parent.AbilityVFXController)
local Rounds = require(script.Parent.RoundController)
local Lesson = require(script.Parent.TrainingLesson)
local Gama=require(Shared.Abilities.GamakichiState)
local KcmRasengan=require(Shared.Abilities.KcmRasenganRules)
local Extras=require(Shared.Abilities.NarutoExtraCatalog)
local Targeting=require(script.Parent.AbilityTargeting)
local Travel=require(script.Parent.KamuiAim)
local Feedback=require(script.Parent.VFXController)
local quickKey: Enum.KeyCode? = nil
local UpgradeQueue=require(Shared.Abilities.RasenganUpgradeQueue)
local QuickRules=require(Shared.Abilities.RasenganQuickCast)
type QuickPlan={model:Model,target:Model?,wanted:string,steps:{string},awaiting:string?,castId:number,sentAt:number,sage:boolean,kcm:boolean,touch:boolean?,delta:Vector2?}
local quickPlan:QuickPlan?=nil
local upgrades: UpgradeQueue.State? = nil
local upgradeCharacter: Model? = nil
local pendingAbility: string? = nil
local function clearUpgrades()
 quickPlan=nil
 if upgrades then UpgradeQueue.clear(upgrades) end
 upgrades=nil; upgradeCharacter=nil
end
local SageRules=require(game.ReplicatedStorage.Shared.Abilities.SageRasenganRules)
local Pointer=require(script.Parent.AbilityPointerInput)
local Camera=require(script.Parent.CameraController)
local Throw=require(script.Parent.ItemThrowInput)
local Controller = { Changed = Instance.new("BindableEvent") }
local remote: RemoteEvent? = nil
local serial, pendingId, pendingAt = 0, 0, 0
local corrections: { [string]: number } = {}
local correctionModel: Model? = nil
-- Corrections bridge replication latency; replicated deadlines remain authoritative after that window.
local correctionUntil = 0
local correctionRefreshAt: number? = nil
local lastReason = ""
local rejection: string? = nil
local rejectionUntil=0
function Controller.Rejection():string?
 return if os.clock()<rejectionUntil then rejection else nil
end
local selectingCommand: string? = nil
local heldEntry: Model? = nil
local needsTarget = Targeting.IsTargeted
function Controller.CancelCloneCommand()
 heldEntry=nil
 Throw.cancel()
 rejection=nil
	selectingCommand = nil; quickKey = nil; Targeting.Clear(); Players.LocalPlayer:SetAttribute("SelectingCloneTarget", nil); lastReason = ""
end
function Controller.SelectedAbility(): string? return selectingCommand end
function Controller.GetUpgradeQueue(): {string} return if upgrades then table.clone(upgrades.items) else {} end
function Controller.GetQueuedUpgrade(id: string): boolean
 local queue=upgrades
 return queue~=nil and not queue.closed and (queue.awaiting==id or table.find(queue.items,id)~=nil)
end
function Controller.IsSelectingCloneTarget(): boolean return selectingCommand~=nil end
function Controller.ClearCooldownCorrections()
 if not RunService:IsStudio() then return end
 corrections={};correctionUntil=0;Controller.Changed:Fire()
end
local function sasukeContinuation(id:string):boolean
 local m=Players.LocalPlayer.Character;if not m or m:GetAttribute("HeroId")~="Sasuke" then return false end
 local fireId=m:GetAttribute("SasukeFireId")
 if (id=="SasukeFireball" or id=="PhoenixFlowers") and fireId==id and ((m:GetAttribute("SasukeFireUntil") or 0) :: number)>workspace:GetServerTimeNow() then return true end
 return (id=="ChidoriNagashi" and ((m:GetAttribute("NagashiUntil") or 0) :: number)>workspace:GetServerTimeNow()) or (id=="Amaterasu" and ((m:GetAttribute("AmaterasuControlUntil") or 0) :: number)>workspace:GetServerTimeNow()) or (id=="Sharingan" and ((m:GetAttribute("SasukeMode") or 0) :: number)>0) or (id=="SusanooRibs" and m:GetAttribute("SusanooForm")==1) or (id=="Amenotejikara" and ((m:GetAttribute("AmenotejikaraSelectingUntil") or 0) :: number)>workspace:GetServerTimeNow())
end
function Controller.Cooldown(id: string): (number,number)
 if id=="CloneShuriken" or id=="KuramaCloneCombo" then id="ShadowClones" end
 if sasukeContinuation(id) then return 0,0 end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Madara" then id=Madara.cooldownKey(id) end
 id=Obito.cooldownKey(id)
 id=Nagato.cooldownKey(id)
 if Sasuke.Spells[id] then id=Sasuke.cooldownKey(id) end
 id=KcmRasengan.cooldownKey(id)
 if id=="MeditationCast" then id="SageMode" end
	if RunService:IsStudio() and Players.LocalPlayer:GetAttribute("DeveloperNoCooldown")==true then return 0,0 end
	local model = Players.LocalPlayer.Character; if not model then return 0,0 end
	if id=="ItachiFlame" and ((model:GetAttribute("AmaterasuControlUntil") or 0) :: number)>workspace:GetServerTimeNow() then return 0,0 end
 if id=="ItachiWater" and model:GetAttribute("ItachiDecoy") then return 0,0 end
 id=Itachi.key(id)
 id=Neji.key(id)
	if id=="GuySix" then id="GuyGate" end
 if id=="GuyGate" and ((model:GetAttribute("GuyAdvanceUntil") or 0) :: number)>workspace:GetServerTimeNow() then
  local state=Players.LocalPlayer:FindFirstChild("HeroState")
  if state and ((model:GetAttribute("GuyGate") or 0) :: number)<((state:GetAttribute("Rank_GuyGate") or 0) :: number) then return 0,0 end
 end
 local deadline = model:GetAttribute("Ready_" .. id)
	if id=="RinneRebirth" and Players.LocalPlayer:GetAttribute("NarakaRound")==model:GetAttribute("RoundId") then deadline=Players.LocalPlayer:GetAttribute("NarakaRebirthReady") end
	local now=workspace:GetServerTimeNow()
	local replicated=if typeof(deadline)=="number" then deadline else 0
	local finish=math.max(replicated,if correctionModel==model and now<correctionUntil and correctionRefreshAt==model:GetAttribute("ArenaRefreshAt") then corrections[id] or 0 else 0)
	local left=finish-now
	if left<=0 then return 0,0 end
	if id=="RinneRebirth" then return left,Arena.cooldown(model,Nagato.Spells.RinneRebirth.cd) end
	local start=model:GetAttribute("CooldownStart_"..id)
	if finish>replicated or typeof(start)~="number" then start=if pendingAt>0 and now-pendingAt<1.5 then pendingAt else now end
	return left,math.max(left,finish-(start :: number))
end
function Controller.Remaining(id: string): number
	local remaining=Controller.Cooldown(id)
	return remaining
end
function Controller.Unavailable(summonOrder: boolean?): string?
	local player = Players.LocalPlayer; local model = player.Character
	local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
	if not model or not humanoid or humanoid.Health <= 0 or model:GetAttribute("CombatDisabled") == true or player:GetAttribute("Eliminated") == true then return "Недоступно" end
	if player:GetAttribute("HeroSelectionOpen")==true then return "Выберите героя" end
	if player:GetAttribute("ShopOpen") == true then return "Закройте магазин" end
	if Input:GetFocusedTextBox() then return "Ввод текста" end
	if Gui.MenuIsOpen or player:GetAttribute("StatsOpen")==true or player:GetAttribute("DeveloperConsoleOpen")==true then return "Закройте меню" end
	local match = ReplicatedStorage:FindFirstChild("SurvivalState")
	if not match or match:GetAttribute("Phase") ~= "InProgress" then return "Ожидание матча" end
	local now=workspace:GetServerTimeNow()
	local sleep=(model:GetAttribute("SleepUntil") or 0) :: number
	if sleep>now then return string.format("Вы спите ещё %.1f с",sleep-now) end
	if not summonOrder and model:GetAttribute("CombatState") == "Stunned" then
		local left=((model:GetAttribute("CombatStunUntil") or 0) :: number)-now
		return if left>0 then string.format("Вы под контролем ещё %.1f с",left) else "Вы под контролем"
	end
	if not summonOrder and model:GetAttribute("AbilityId") ~= "" and model:GetAttribute("AbilityId") ~= nil then return "Подготовка" end
	if pendingId > 0 and now - pendingAt < 1.5 then return "Ожидание ответа" end
	return nil
end
local function eyeActivation(id:string):Kit.EyeActivation?
 local player=Players.LocalPlayer
 local hero=player:GetAttribute("HeroId")
 local model=player.Character
 local state=player:FindFirstChild("HeroState")
 if not state or not model then return nil end
 if hero=="Sasuke" then
  return Kit.eyeActivation("Sasuke",id,(state:GetAttribute("Rank_SasukeEyes") or 0) :: number,((model:GetAttribute("SasukeMode") or 0) :: number)>0)
 elseif hero=="Obito" then
  if model:GetAttribute("ObitoPhase") then return nil end
  return Kit.eyeActivation("Obito",id,(state:GetAttribute("Rank_ObitoEye") or 0) :: number,model:GetAttribute("ObitoEye")==true)
 elseif hero=="Kakashi" then
  return Kit.eyeActivation("Kakashi",id,(state:GetAttribute("Rank_KakashiEye") or 0) :: number,model:GetAttribute("KakashiEyeActive")==true)
 elseif hero=="Itachi" then
  return Kit.eyeActivation("Itachi",id,(state:GetAttribute("Rank_ItachiEye") or 0) :: number,model:GetAttribute("ItachiEye")==true)
 elseif hero=="Madara" then
  return Kit.eyeActivation("Madara",id,(state:GetAttribute("Rank_MadaraEye") or 0) :: number,model:GetAttribute("MadaraEye")==true)
 end
 return nil
end
local function eyeFee(id:string):number
 local m=Players.LocalPlayer.Character
 if m and m:GetAttribute("Arena") then return 0 end
 local opening=eyeActivation(id)
 return if opening then opening.mana else 0
end
local GearPrice=require(game.ReplicatedStorage.Shared.Game.EquipmentRules)
local function basePrice(id: string): number
 local player=Players.LocalPlayer
 if Itachi.Spells[id] then
  local state=player:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..Itachi.Spells[id].line) or 1) :: number else 1
  local m=player.Character
  if id=="ItachiFlame" and m and ((m:GetAttribute("AmaterasuControlUntil") or 0) :: number)>workspace:GetServerTimeNow() then return 0 end
  return Itachi.cost(id,rank,player.Character)+eyeFee(id)
 end
 if Zabuza.Spells[id] then
  local state=player:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..Zabuza.Spells[id].line) or 1) :: number else 1
  return Zabuza.cost(id,math.max(1,rank))
 end
 if Neji.Spells[id] then
  local state=player:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..Neji.Spells[id].line) or 1) :: number else 1
  local m=player.Character
  return Neji.cost(id,rank,m~=nil and (m:GetAttribute("NejiCast")==id or (id=="NejiEye" and m:GetAttribute("NejiEye")==true)))
 end
 if Guy.Spells[id] then
  local state=Players.LocalPlayer:FindFirstChild("HeroState")
  return Guy.cost(id,if state then (state:GetAttribute("Rank_GuyNingame") or 0) :: number else 0)
 end
 local madara=Madara.Spells[id]
 if madara and player:GetAttribute("HeroId")=="Madara" then
  local model=player.Character
  local state=player:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..madara.line) or 1) :: number else 1
  id=Madara.fireVariant(id,rank,if model then GearPrice.budget(model,(model:GetAttribute("Mana") or 0) :: number) else 0)
  local avatars=0
  if id=="MadaraSusanoo" and state and ((state:GetAttribute("Level") or 1) :: number)>=20 then
   for _,clone in game:GetService("CollectionService"):GetTagged("MadaraWoodClone") do
    local hp=clone:FindFirstChildOfClass("Humanoid")
    if hp and hp.Health>0 and clone:GetAttribute("SummonOwner")==player.UserId and clone:GetAttribute("MadaraForm")~=2 then avatars+=1 end
   end
  end
  return Madara.cost(id,rank,if model then (model:GetAttribute("MaxMana") or 0) :: number else 0,model~=nil and (model:GetAttribute("MadaraEye")==true or model:GetAttribute("Arena")==true),avatars)
 end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Obito" and Obito.Spells[id] then
  local model=Players.LocalPlayer.Character
  if model and (((id=="ObitoEye" or id=="ObitoMangekyo") and model:GetAttribute("ObitoEye")) or (id=="ObitoPhase" and model:GetAttribute("ObitoPhase")) or (id=="ObitoDimension" and model:GetAttribute("ObitoDimension"))) then return 0 end
  local state=Players.LocalPlayer:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..Obito.Spells[id].line) or 1) :: number else 1
  return Obito.cost(id,rank,if model then (model:GetAttribute("MaxMana") or 0) :: number else 0)+eyeFee(id)
 end
 local k=Kakashi.Spells[id]
 if k then
  local p=Players.LocalPlayer
  local state=p:FindFirstChild("HeroState")
  return Kakashi.cost(k,if state then (state:GetAttribute("Rank_"..k.line) or 0) :: number else 0,p.Character~=nil and p.Character:GetAttribute("KakashiEyeActive")==true)+eyeFee(id)
 end
 local spell=Nagato.Spells[id]
 if spell then
  local state=Players.LocalPlayer:FindFirstChild("HeroState")
  return Nagato.cost(spell,if state then (state:GetAttribute("Rank_"..spell.line) or 0) :: number else 0)
 end
 if Extras[id] then return Extras[id].mana end
 if id=="KuramaBomb" then return 300 end
 if id=="Amaterasu" and sasukeContinuation(id) then return 0 end
 if sasukeContinuation(id) then return 0 end
 if Sasuke.Spells[id] then
  local state=player:FindFirstChild("HeroState")
  local cost=Sasuke.cost(id,if state then (state:GetAttribute("Rank_"..Sasuke.Spells[id].line) or 0) :: number else 0)
  if id=="CompleteSusanoo" and player.Character then cost+=((player.Character:GetAttribute("MaxMana") or 0) :: number)*.25 end
  return cost+eyeFee(id)
 end
 if id=="MeditationCast" then id="SageMode" end
 local state=Players.LocalPlayer:FindFirstChild("HeroState")
 return if SageRules.Costs[id] then SageRules.Costs[id] elseif id=="RikudoHY" or id=="RikudoHZ" then 1800 elseif id=="KcmDash" then 100 elseif id=="Odama" or id=="Rasenshuriken" then 200 elseif id=="SageMode" then 25 elseif id == "Rasengan" then 100 elseif id == "ShadowClones" then 200 elseif id=="Gamakichi" then Gama.rank(if state then (state:GetAttribute("Rank_Gamakichi") or 0) :: number else 0) or 0 else 0
end
function Controller.Cost(id:string):number
 return GearPrice.price(Players.LocalPlayer.Character,id,basePrice(id))
end
local Progression = require(game.ReplicatedStorage.Shared.Abilities.HeroAbilityProgression)
function Controller.IsUnlocked(id: string): boolean
 local player = Players.LocalPlayer
 local state = player:FindFirstChild("HeroState")
 return state ~= nil and Progression.unlocked(tostring(player:GetAttribute("HeroId")), id, (state:GetAttribute("Level") or 0) :: number)
end
local function silenceReason(model:Model?):string?
 if model and ((model:GetAttribute("ItachiDisarmUntil") or 0) :: number)>workspace:GetServerTimeNow() then return "Изанами · техники заблокированы" end
 if model and ((model:GetAttribute("ItemSilenceUntil") or 0) :: number)>workspace:GetServerTimeNow() then return "Безмолвие" end
 if model and ((model:GetAttribute("NejiSilenceUntil") or 0) :: number)>workspace:GetServerTimeNow() then return "Точки чакры закрыты" end
 return nil
end
local function unlockHint(level:number?):string
 return if level then "Откроется на уровне "..level else "Техника ещё не открыта"
end
function Controller.AbilityUnavailable(id: string): string?
 if not Controller.IsUnlocked(id) then
  return unlockHint(Progression.levelFor(tostring(Players.LocalPlayer:GetAttribute("HeroId")),id))
 end
 local obitoModel=Players.LocalPlayer.Character
 local silence=silenceReason(obitoModel)
 if silence then return silence end
 if obitoModel and Zabuza.Spells[id] then
  if obitoModel:GetAttribute("ZabuzaCast") then return "Техника выполняется" end
  if id=="ZabuzaVanish" and not obitoModel:GetAttribute("ZabuzaMist") then return "Сначала вызови туман" end
  if id=="ZabuzaVanish" and obitoModel:GetAttribute("ZabuzaHidden") then return "Уже в тумане" end
  if ((obitoModel:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return Controller.Unavailable()
 end
 if obitoModel and Neji.Spells[id] then
  local casting=obitoModel:GetAttribute("NejiCast")
  if casting and not (casting=="NejiSpin" and id==casting) then return "Техника выполняется" end
  if ((obitoModel:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return Controller.Unavailable()
 end
 if obitoModel and Guy.Spells[id] then
  local state=Players.LocalPlayer:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_GuyGate") or 0) :: number else 0
  if id=="GuyGate" and obitoModel:GetAttribute("GuyGate") and ((obitoModel:GetAttribute("GuyAdvanceUntil") or 0) :: number)<=workspace:GetServerTimeNow() then return "Окно перехода закрылось" end
  if not Guy.available(id,(obitoModel:GetAttribute("GuyGate") or 0) :: number,rank,(obitoModel:GetAttribute("GuySteps") or 0) :: number) then return "Недоступно на текущих вратах" end
  if ((obitoModel:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return Controller.Unavailable()
 end
 local opening=eyeActivation(id)
 if opening and Controller.Remaining(opening.key)>0 then return "Глаз восстанавливается" end
 if obitoModel and Itachi.Spells[id] then
  local reason=Controller.Unavailable() or Itachi.gate(id,obitoModel,workspace:GetServerTimeNow())
  if reason then return reason end
  if ((obitoModel:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return nil
 end
 if obitoModel and obitoModel:GetAttribute("HeroId")=="Madara" and Madara.Spells[id] then
  if ((obitoModel:GetAttribute("MadaraBusyUntil") or 0) :: number)>workspace:GetServerTimeNow() then return "Подготовка техники" end
  local reason=Controller.Unavailable() or Madara.gate(id,(obitoModel:GetAttribute("MadaraForm") or 0) :: number)
  if reason then return reason end
  if not Madara.canPay(id,(obitoModel:GetAttribute("Mana") or 0) :: number,Controller.Cost(id),(obitoModel:GetAttribute("MaxMana") or 0) :: number) then return "Недостаточно чакры" end
  return nil
 end
 if obitoModel and obitoModel:GetAttribute("HeroId")=="Obito" and Obito.Spells[id] then
  local reason=Controller.Unavailable()
  if reason then return reason end
  local mana=(obitoModel:GetAttribute("Mana") or 0) :: number
  local cost=Controller.Cost(id)
  if id=="ObitoDimension" and not obitoModel:GetAttribute("ObitoDimension") and mana-cost<=Obito.ChakraReserve then return "Для входа нужно больше "..(cost+Obito.ChakraReserve).." чакры" end
  if mana<cost then return "Недостаточно чакры" end
  return Obito.gate(id,opening~=nil or obitoModel:GetAttribute("ObitoEye")==true,obitoModel:GetAttribute("ObitoPhase")==true,obitoModel:GetAttribute("ObitoDimension")==true,(opening~=nil and opening.mode==2) or obitoModel:GetAttribute("ObitoMangekyo")==true,obitoModel:GetAttribute("ObitoRealm")~=nil)
 end
 local kakashi=Kakashi.Spells[id]
 if kakashi then
  local common=Controller.Unavailable()
  if common then return common end
  local player=Players.LocalPlayer
  if player:GetAttribute("HeroId")~="Kakashi" then return "Другой герой" end
  local state=player:FindFirstChild("HeroState")
  local rank=if state then (state:GetAttribute("Rank_"..kakashi.line) or 0) :: number else 0
  if rank<kakashi.minRank then return "Нужен ранг "..kakashi.minRank end
  local c=player.Character
  if not c then return "Нет героя" end
  if c:GetAttribute("KakashiDimension") then return "В измерении Камуи" end
  local now=workspace:GetServerTimeNow()
  local reason=Kakashi.gate(id,opening~=nil or c:GetAttribute("KakashiEyeActive")==true,(opening~=nil and opening.mode==2) or c:GetAttribute("KakashiMangekyoActive")==true,((c:GetAttribute("RaikiriUntil") or 0) :: number)>now,c:GetAttribute("KakashiBuried")==true,c:GetAttribute("ObitoRealm")~=nil)
  if reason then return reason end
  if ((c:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return nil
 end
 local spell=Nagato.Spells[id]
 if spell then
  local common=Controller.Unavailable()
  if common then return common end
  local player=Players.LocalPlayer
  local state=player:FindFirstChild("HeroState")
  if player:GetAttribute("HeroId")~="Nagato" then return "Другой герой" end
  if not state or ((state:GetAttribute("Rank_"..spell.line) or 0) :: number)<(spell.minRank or 1) then return "Нужен ранг "..(spell.minRank or 1) end
  if id=="ReceiverThrow" and player.Character and ((player.Character:GetAttribute("ReceiverThrowUntil") or 0) :: number)<=workspace:GetServerTimeNow() then return "Сначала активируйте стойку Куройбо" end
  if id=="KyuinCancel" and player.Character and ((player.Character:GetAttribute("KyuinUntil") or 0) :: number)<=workspace:GetServerTimeNow() then return "Кьюин не активен" end
  if player.Character and ((player.Character:GetAttribute("Mana") or 0) :: number)<Controller.Cost(id) then return "Недостаточно чакры" end
  return nil
 end
 if Sasuke.Spells[id] then
  local cancelNagashi=(id=="ChidoriNagashi" or id=="SasukeFireball" or id=="PhoenixFlowers") and sasukeContinuation(id)
  local common=Controller.Unavailable(id=="SasukeModeOff" or id=="SusanooEnd" or cancelNagashi);if common then return common end
  if cancelNagashi then return nil end
  local player=Players.LocalPlayer;local m=player.Character;local state=player:FindFirstChild("HeroState")
  if player:GetAttribute("HeroId")~="Sasuke" or not m or not state then return "Другой герой" end
  local function n(key:string):number return (m:GetAttribute(key) or 0) :: number end
  if not Kit.allowed("Sasuke",id,n("SusanooForm")) then return "Недоступно в этой форме" end
  local reason=SasukeRules.reason(id,{rank=(state:GetAttribute("Rank_"..Sasuke.Spells[id].line) or 0) :: number,mode=if opening then opening.mode else n("SasukeMode"),held=m:GetAttribute("ChidoriHeld")==true,readyAt=n("ChidoriReadyAt"),now=workspace:GetServerTimeNow(),form=n("SusanooForm"),kirinAt=n("KirinReadyAt"),kirinUntil=n("KirinUntil"),spheres=n("ChibakuCount"),beasts=n("SasukeBijuu")})
  if reason then return reason end
  if id~="SusanooEnd" and n("SasukeCastUntil")>workspace:GetServerTimeNow() then return "Подготовка техники" end
  if n("SasukeFireUntil")>workspace:GetServerTimeNow() and id~="SasukeModeOff" then return "Идёт техника огня: нажмите её кнопку для отмены" end
  if id=="ChakraAbsorb" then return "На поле пока нет источников чакры хвостатых" end
  if n("Mana")<Controller.Cost(id) and id~="SasukeModeOff" then return "Недостаточно чакры" end
  return nil
 end
 if not Kit.allowed(tostring(Players.LocalPlayer:GetAttribute("HeroId")),id) then return "Недоступно в этом наборе" end
 if id=="MeditationCast" then return Controller.AbilityUnavailable("SageMode") end
	if not (Config.PrototypeEnabled :: { [string]: boolean })[id] then return "В разработке" end
	local unavailable = Controller.Unavailable(id=="ChakraCloakCancel" or id=="CloneCommand" or id=="KcmCancel" or id=="GamakichiOil" or id=="GamakichiChop"); if unavailable then return unavailable end
	local player = Players.LocalPlayer; local model = player.Character; if not model then return "Недоступно" end
	if (id=="RikudoHY" or id=="RikudoHZ") and model:GetAttribute("RikudoRangedGranted")~=true then return "Нужен активный Рикудо" end
 if id=="KuramaBomb" and model:GetAttribute("KuramaActive")~=true then return "Нужна полная форма Курамы" end
 if ((model:GetAttribute("KuramaBombPreparingUntil") or 0) :: number)>workspace:GetServerTimeNow() then return "Подготовка Бомбы хвостатого" end
 if id~="ChakraCloakCancel" and (((model:GetAttribute("NarutoComboPreparingUntil") or 0) :: number)>workspace:GetServerTimeNow() or ((model:GetAttribute("NarutoExtraPreparingUntil") or 0) :: number)>workspace:GetServerTimeNow()) then return "Подготовка техники" end
 local extra=Extras[id]
 if extra then
  local variant=tostring(model:GetAttribute("RasenganVariant") or "")
  local kcm=model:GetAttribute("KcmActive")==true;local rank=(model:GetAttribute("KcmRank") or 0) :: number
  if extra.chakra>((model:GetAttribute("KuramaChakra") or 0) :: number) then return "Недостаточно чакры Курамы" end
  if id=="MiniRasenshuriken" and (not kcm or (variant~="Rasengan" and variant~="KcmRasenganBook" and variant~="PlanetaryRasengan")) then return "KCM → подготовьте ветку Расенгана" end
  if id=="RasenshurikenEnlarge" and (variant~="Rasenshuriken" or model:GetAttribute("RasenganPhase")~="Holding" or ((model:GetAttribute("RasenshurikenUpgradeBase") or 0) :: number)>0) then return "Нужен готовый обычный Расенсюрикен" end
  if id=="PlanetaryRasenganAim" and (not kcm or variant~="PlanetaryRasengan" or model:GetAttribute("RasenganPhase")~="Holding") then return "Подготовьте планетарный Расенган в KCM" end
  if id=="CloneShuriken" and (model:GetAttribute("SageTechniquesReady")~=true or (variant~="Rasenshuriken" and variant~="RasenRenShuriken")) then return "Нужен Расенсюрикен и готовность техник мудреца" end
  if (id=="KuramaCloneCombo" or id=="KuramaThreeHead") and model:GetAttribute("KuramaActive")~=true then return "Нужна полная Курама" end
  if id=="KuramaThreeHead" and (((model:GetAttribute("MeditationCloneCount") or 0) :: number)<2 or model:GetAttribute("KuramaThreeHeadActive")==true) then return "Курама → 4 → E: подготовьте двух медитирующих клонов" end
  if (id=="ChakraCloak" or id=="KuramaHead") and (not kcm or rank<2) then return "Нужен KCM II" end
  end
 local state = player:FindFirstChild("HeroState"); local level = if state then state:GetAttribute("Level") else nil
 local line=if id=="KcmDash" or id=="KcmCancel" then "KCM" elseif id=="MeditationToggle" or id=="MeditationRecall" then "SageMode" elseif id=="CloneCommand" then "ShadowClones" elseif id=="GamakichiOil" or id=="GamakichiChop" then "Gamakichi" else id
 if (id=="KCM" or id=="KcmDash" or id=="KcmCancel" or id=="GamakichiOil" or id=="GamakichiChop" or id=="Rasengan" or id=="ShadowClones" or id=="Gamakichi" or id=="SageMode" or id=="MeditationToggle" or id=="MeditationRecall" or id=="CloneCommand") and (not state or (if id=="CloneCommand" then math.max((state:GetAttribute("Rank_ShadowClones") or 0) :: number,(state:GetAttribute("Rank_Gamakichi") or 0) :: number) else ((state:GetAttribute("Rank_"..line) or 0) :: number))<1) then return "Не изучено" end
	if id=="MeditationRecall" and (model:GetAttribute("MeditationCloneCount") or 0)==0 then return "Нет медитирующих клонов" end
	if KcmRasengan.isBranch(id) then
  if model:GetAttribute("KcmRasenganGranted")~=true then return "Нужен KCM I или II" end
  if not KcmRasengan.allowed(id,tostring(model:GetAttribute("RasenganVariant")),tostring(model:GetAttribute("RasenganPhase")),workspace:GetServerTimeNow(),(model:GetAttribute("RasenganReadyAt") or 0) :: number,(model:GetAttribute("RasenganExpiresAt") or 0) :: number) then return "Сначала сформируйте Расенган в KCM" end
 end
 if SageRules.isBranch(id) then
  local now=workspace:GetServerTimeNow()
  if not SageRules.allowed(id,tostring(model:GetAttribute("RasenganVariant")),tostring(model:GetAttribute("RasenganPhase")),now,(model:GetAttribute("RasenganReadyAt") or 0) :: number,(model:GetAttribute("RasenganExpiresAt") or 0) :: number,if typeof(level)=="number" then level else 0,model:GetAttribute("SageTechniquesReady")==true) then
   return if id=="ChoOdama" then "Мудрец, уровень 16 → 1 → T" elseif id=="SageRasenganStrike" then "Мудрец → 1 → F" else "Мудрец → 1 → R или G"
  end
  if id=="SageRasenganStrike" and model:GetAttribute("RasenganSagePrepared")~=true then return "Нужен Расенган, подготовленный в режиме мудреца" end
 end
 if id=="Odama" or id=="Rasenshuriken" then
  if (model:GetAttribute("KcmActive")==true and model:GetAttribute("KcmRasenganGranted")~=true) or model:GetAttribute("KuramaActive")==true or (model:GetAttribute("SagePhase")~=nil and model:GetAttribute("SagePhase")~="" and model:GetAttribute("SagePhase")~="Active") then return "Нужна обычная форма или готовый режим мудреца" end
  local rank=if state then (state:GetAttribute("Rank_Rasengan") or 0) :: number else 0
  local untilAt=(model:GetAttribute("RasenganVariantUntil") or 0) :: number
  local wanted=if id=="Odama" or model:GetAttribute("RasenganVariant")=="Rasengan" then "Rasengan" else "Odama"
  if rank<(if id=="Odama" then 2 else 3) then return if id=="Odama" then "Нужен II ранг Расенгана" else "Нужен III ранг Расенгана" end
  if model:GetAttribute("RasenganVariant")~=wanted and not (wanted=="Odama" and model:GetAttribute("RasenganVariant")=="KcmRasenganBook") then return if id=="Odama" then "Сначала 1 → Q — Расенган" else "Сначала Q — Расенган" end
  if untilAt<=workspace:GetServerTimeNow() then return "Окно усиления закрыто" end
 end
 if id=="RasenshurikenThrow" and (not SageRules.isShuriken(tostring(model:GetAttribute("RasenganVariant"))) or model:GetAttribute("RasenganPhase")~="Holding") then return "1 → R — подготовьте Расенсюрикен" end
	if id=="KuramaForm" then
  if model:GetAttribute("KcmActive")==true then return "Сначала выйдите из KCM: 5 → Q" end
  if model:GetAttribute("KuramaLocked")==true then return "Форма Курамы уже действует" end
  if ((model:GetAttribute("KuramaChakra") or 0) :: number)<2500 then return "Нужно 2500 чакры Курамы" end
 end
 local kcm=model:GetAttribute("KcmActive")==true
 if id=="KCM" and not kcm and state and state:GetAttribute("Rank_KCM")==3 and model:GetAttribute("HagoromoUnlocked")~=true then return "Для Рикудо нужен дар Хагоромо" end
 if id=="KCM" and model:GetAttribute("KcmAllowed")~=true then
  if kcm then return "Режим уже действует • 5 → Q — выйти" end
  return "Сначала завершите текущий режим"
 end
 if id=="KCM" and ((model:GetAttribute("KuramaChakra") or 0) :: number)<200 then return "Нужно 200 чакры Курамы" end
 if id=="KcmCancel" and not kcm then return "KCM не активен" end
 if id=="KcmDash" and model:GetAttribute("KcmDashReady")~=true then return "Рывок доступен в KCM" end
 if id=="Gamakichi" and kcm then return "Недоступно в KCM" end
 if id=="KuramaConvert" and (typeof(level)~="number" or level<16 or ((model:GetAttribute("KuramaChakra") or 0) :: number)<200) then return "Уровень 16 и 200 чакры Курамы" end

 local mana = model:GetAttribute("Mana")
 if id=="SageMode" and model:GetAttribute("SagePhase")~="" and model:GetAttribute("SagePhase")~=nil then return "Режим уже действует" end
 if id=="SageMode" and model:GetAttribute("RasenganHeld")==true then return "Сначала используйте заряд Расенгана" end
 if id=="SageMode" and model:GetAttribute("RikudoActive")==true then return "В Рикудо нельзя заново включить режим мудреца" end
 local cost = Controller.Cost(id)
	if cost > 0 and (typeof(mana) ~= "number" or mana < cost) then return "Недостаточно маны" end
	if id == "CloneCommand" and (model:GetAttribute("NativeCloneCount") or 0) == 0 and (model:GetAttribute("GamakichiCount") or 0)==0 then return "Нет клонов" end
 if (id=="GamakichiOil" or id=="GamakichiChop") and (model:GetAttribute("GamakichiCount") or 0)==0 then return "Нет Гамакичи" end
 if id=="GamakichiChop" and model:GetAttribute("GamakichiAdult")~=true then return "Только взрослый Гамакичи" end
 return nil
end
local function reject(reason: string): boolean
 rejection=reason;rejectionUntil=os.clock()+2
 lastReason=reason; Controller.Changed:Fire(); return false
end
function Controller.SelectionChanged()
 reject("Набор техник изменился · выберите заново")
end
function Controller.RejectTouch(reason:string)
 reject(reason)
end
local function cooldownReason(id:string):string?
 local left=Controller.Remaining(id)
 return if left>0 then string.format("Перезарядка · ещё %.1f с",math.ceil(left*10)/10) else nil
end
local function aimReason(id:string):string?
 if QuickRules.isKcmFinish(id) then
  local reason,remaining=Controller.QuickStatus(id)
  return reason or (if remaining>0 then "Способность восстанавливается" else nil)
 end
 return Controller.AbilityUnavailable(id)
end
function Controller.CheckCast(id:string):boolean
 local reason=Controller.AbilityUnavailable(id) or cooldownReason(id)
 if reason then return reject(reason) end
 return true
end
function Controller.BeginTarget(id: string): boolean
 Throw.cancel()
 if not needsTarget(id) then return false end
 local reason=aimReason(id)
 if reason then return reject(reason) end
 local cooldown=cooldownReason(id)
 if cooldown then return reject(cooldown) end
 if id=="ObitoTravel" and not Travel.begin() then return reject("Дождитесь входа в Камуи") end
 rejection=nil
 quickKey=nil; selectingCommand=id; Players.LocalPlayer:SetAttribute("SelectingCloneTarget",true)
 lastReason="ЛКМ — применить · ПКМ — отмена"; Controller.Changed:Fire(); return true
end
function Controller.BeginCloneCommand(): boolean return Controller.BeginTarget("CloneCommand") end
function Controller.PickCloneTarget(point: Vector2?): Model? return Targeting.PickModel(point) end
function Controller.ConfirmTarget(point: Vector2?): boolean
 if not selectingCommand then return false end
 if selectingCommand=="ObitoTravel" and pendingAbility=="ObitoTravel" then return false end
 local target,reason=Targeting.Evaluate(selectingCommand,point)
 if reason then return reject(reason) end
 if QuickRules.isKcmFinish(selectingCommand) then
  if typeof(target)~="Instance" or not (target :: Instance):IsA("Model") then return reject("Выберите врага") end
  return Controller.QuickCast(selectingCommand,target)
 end
 return Controller.TryCast(selectingCommand,target)
end
function Controller.Command(mode: string): boolean
 if mode=="Follow" or mode=="Hold" then return Controller.TryCast("CloneCommand",mode) end
 if not Controller.BeginCloneCommand() then return false end
 return Controller.ConfirmTarget()
end
local function finishSelection()
 selectingCommand=nil;quickKey=nil;Targeting.Clear()
 -- Leave the aiming click consumed for the other input listeners this frame.
 RunService.PreRender:Once(function()
  if not selectingCommand then Players.LocalPlayer:SetAttribute("SelectingCloneTarget",nil) end
 end)
end
local function dispatch(id: string, selectedTarget: any): boolean
	Throw.cancel()
	if not remote or not Config.Abilities[id] then return false end
	if not Controller.CheckCast(id) then return false end
	local model = Players.LocalPlayer.Character; if not model then return false end
	local target = if needsTarget(id) or id=="RasenshurikenThrow" then selectedTarget else nil
	-- A running fire breath is cancelled by its own button; no new aim is needed.
	if (id=="SasukeFireball" or id=="PhoenixFlowers") and sasukeContinuation(id) then
		local root=model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return false end
		target=root.Position
	end
	if needsTarget(id) and not target then return Controller.BeginTarget(id) end
	serial += 1; if serial > Config.MaxRequestId then return false end
	pendingId = serial; pendingAt = workspace:GetServerTimeNow(); pendingAbility=id; lastReason = ""; rejection=nil
 -- The hold is only an intent. Only a confirmed entry may detach the camera.
 heldEntry=if id=="ObitoDimension" and Input:IsKeyDown(Enum.KeyCode.E) then model else nil
 if selectingCommand and id~="ObitoTravel" then finishSelection() end
	if target then remote:FireServer(serial, model, id, target, Rounds.Current())
	else remote:FireServer(serial, model, id, Rounds.Current()) end
	Controller.Changed:Fire(); return true
end
local function queueUpgrade(id: string): boolean
 local player=Players.LocalPlayer; local model=player.Character
 if not model then return reject("Недоступно") end
 local now=workspace:GetServerTimeNow()
 local unavailable=Controller.Unavailable()
 if unavailable and unavailable~="Ожидание ответа" then clearUpgrades(); return reject(unavailable) end
 if unavailable=="Ожидание ответа" and pendingAbility~="Rasengan" and pendingAbility~="Odama" and pendingAbility~="Rasenshuriken" then
  return reject(unavailable)
 end
 if (model:GetAttribute("KcmActive")==true and model:GetAttribute("KcmRasenganGranted")~=true) or model:GetAttribute("KuramaActive")==true
  or (model:GetAttribute("SagePhase")~=nil and model:GetAttribute("SagePhase")~="" and model:GetAttribute("SagePhase")~="Active") then
  clearUpgrades(); return reject("Нужна обычная форма или готовый режим мудреца")
 end
 local hero=player:FindFirstChild("HeroState")
 local rank=if hero then (hero:GetAttribute("Rank_Rasengan") or 0) :: number else 0
 if rank<(if id=="Odama" then 2 else 3) then return reject(if id=="Odama" then "Нужен II ранг Расенгана" else "Нужен III ранг Расенгана") end
 local queue=upgrades
 -- Repeated presses on a submitted/queued step never send a second request.
 if queue and not queue.closed and (queue.awaiting==id or queue.stage==id or table.find(queue.items,id)) then return true end
 local cooldown=cooldownReason(id);if cooldown then return reject(cooldown) end
 if ((model:GetAttribute("Mana") or 0) :: number)<Controller.Cost("Odama") then return reject("Недостаточно чакры для усиления") end
 if not queue or queue.closed or upgradeCharacter~=model then
  local variant=model:GetAttribute("RasenganVariant");if variant=="KcmRasenganBook" then variant="Odama" end
  if variant~="Rasengan" and variant~="Odama" then return reject(if id=="Odama" then "Сначала Q — Расенган" else "Сначала Q — Расенган") end
  queue=UpgradeQueue.new((model:GetAttribute("NarutoCastId") or 0) :: number,variant,
   (model:GetAttribute("RasenganVariantUntil") or 0) :: number,nil)
  upgrades=queue; upgradeCharacter=model
 end
 assert(queue)
 local ok,reason=UpgradeQueue.enqueue(queue,id,now)
 if not ok then return reject(if reason=="Window" then "Окно усиления закрыто" else "Сначала Q — Расенган") end
 lastReason=""; Controller.Changed:Fire(); return true
end
function Controller.TryCast(id: string, selectedTarget: any): boolean
 if id=="Odama" or id=="Rasenshuriken" then return queueUpgrade(id) end
 local ok=dispatch(id,selectedTarget)
 if ok then
  clearUpgrades()
  if id=="Rasengan" then
   local model=Players.LocalPlayer.Character
   if model then
    upgradeCharacter=model
    upgrades=UpgradeQueue.new(((model:GetAttribute("NarutoCastId") or 0) :: number)+1,"Rasengan",workspace:GetServerTimeNow()+1.25,"Rasengan")
   end
  end
 end
 return ok
end
function Controller.PreparingQuickCast(id:string):boolean
 return quickPlan~=nil and quickPlan.wanted==id
end
function Controller.QuickStatus(wanted:string):(string?,number,number,number)
 local p=Players.LocalPlayer;local m=p.Character
 if not m then return "Недоступно",0,0,0 end
 local state=p:FindFirstChild("HeroState");local rank=if state then (state:GetAttribute("Rank_Rasengan") or 0) :: number else 0
 local minimum=QuickRules.rank(wanted)
 if not Controller.IsUnlocked(wanted) then return "Техника ещё не открыта",0,0,0 end
 if rank<minimum then return "Нужен ранг "..minimum.." Расенгана",0,0,0 end
 local variant=if m:GetAttribute("RasenganHeld")==true then tostring(m:GetAttribute("RasenganVariant")) else ""
 local steps=QuickRules.plan(variant,wanted,m:GetAttribute("SageTechniquesReady")==true,m:GetAttribute("KcmRasenganGranted")==true)
 if not steps then return "Сначала используйте заряд в руке",0,0,0 end
 local total,remaining,duration=0,0,0
 local function include(id:string)
  local left,length=Controller.Cooldown(id)
  if left>remaining then remaining=left;duration=length end
 end
 for _,id in steps do total+=Controller.Cost(id);include(id) end
 if wanted=="Rasenshuriken" then include("RasenshurikenThrow") end
 if ((m:GetAttribute("Mana") or 0) :: number)<total then return "Недостаточно чакры",remaining,total,duration end
 return Controller.Unavailable(),remaining,total,duration
end

-- A quick cast needs the cost and availability of its whole preparation,
-- even when its final step would be locked as a standalone spell.
function Controller.TouchStatus(id:string,quick:string?):(string?,number,number,number?)
 local key=quick or id
 local p=Players.LocalPlayer
 if not Controller.IsUnlocked(key) then
  local level=Progression.levelFor(tostring(p:GetAttribute("HeroId")),key)
  return unlockHint(level),0,0,level
 end
 if quick then
  local reason,left,cost=Controller.QuickStatus(quick)
  return silenceReason(p.Character) or reason,left,cost,nil
 end
 local reason=Controller.AbilityUnavailable(id)
 return reason,Controller.Remaining(id),if reason then 0 else Controller.Cost(id),nil
end

function Controller.QuickCast(wanted:string,target:Model?):boolean
 local p=Players.LocalPlayer;local m=p.Character;if not m or p:GetAttribute("HeroId")=="Sasuke" then return false end
 if not Controller.IsUnlocked(wanted) then return reject("Техника ещё не открыта") end
 if QuickRules.isKcmFinish(wanted) then
  if m:GetAttribute("KcmRasenganGranted")~=true then return reject("Нужен KCM I или II") end
  if needsTarget(wanted) and not target then
   clearUpgrades()
   return Controller.BeginTarget(wanted)
  end
 end
 local prior=quickPlan
 if prior and prior.model==m and prior.wanted==wanted then return true end
 if wanted~="PlanetaryRasengan" and m:GetAttribute("RasenganHeld")==true and m:GetAttribute("RasenganPhase")~="Consumed"
  and m:GetAttribute("RasenganVariant")==QuickRules.variant(wanted,false,m:GetAttribute("KcmRasenganGranted")==true) then return true end
 local unavailable=Controller.Unavailable()
 if unavailable and unavailable~="Ожидание ответа" then return reject(unavailable) end
 local sage=m:GetAttribute("SageTechniquesReady")==true;local kcm=m:GetAttribute("KcmRasenganGranted")==true
 local variant=tostring(m:GetAttribute("RasenganVariant") or "")
 if m:GetAttribute("RasenganHeld")~=true then variant="" end
 local awaiting:string?=nil
 local castId=(m:GetAttribute("NarutoCastId") or 0) :: number
 if pendingId>0 then
  if pendingAbility~="Rasengan" and pendingAbility~="Odama" and pendingAbility~="Rasenshuriken" then return reject("Дождитесь подготовки") end
  variant=QuickRules.variant(pendingAbility,sage,kcm);awaiting=variant
  castId=if prior then prior.castId else castId+(if pendingAbility=="Rasengan" then 1 else 0)
 elseif prior and prior.awaiting and variant~=prior.awaiting then
  variant=prior.awaiting;awaiting=prior.awaiting;castId=prior.castId
 end
 local steps=QuickRules.plan(variant,wanted,sage,kcm)
 if not steps then return reject(if wanted=="RasenRenShuriken" and not sage then "Парный Расенсюрикен доступен в режиме мудреца" else "Сначала используйте заряд в руке") end
 if #steps==0 and not awaiting then return true end
 local hero=p:FindFirstChild("HeroState");local rank=if hero then (hero:GetAttribute("Rank_Rasengan") or 0) :: number else 0
 if rank<QuickRules.rank(wanted) then return reject("Нужен следующий ранг Расенгана") end
 if (m:GetAttribute("KcmActive")==true and not kcm) or m:GetAttribute("KuramaActive")==true then return reject("Недоступно в текущей форме") end
 if wanted=="Rasenshuriken" and Controller.Remaining("RasenshurikenThrow")>0 then return reject("Бросок восстанавливается") end
 local total=0
 for _,id in steps do
  local cooldown=cooldownReason(id);if cooldown then return reject(cooldown) end
  total+=Controller.Cost(id)
 end
 if ((m:GetAttribute("Mana") or 0) :: number)<total then return reject("Нужно "..total.." чакры на подготовку") end
 clearUpgrades()
 if target then finishSelection() else Controller.CancelCloneCommand() end
 if steps[1]=="Rasengan" then castId+=1 end
 local now=workspace:GetServerTimeNow()
 quickPlan={model=m,target=target,wanted=wanted,steps=steps,awaiting=awaiting,castId=castId,sentAt=if awaiting then (if prior then prior.sentAt else pendingAt) else now-.36,sage=sage,kcm=kcm}
 lastReason="";Controller.Changed:Fire();return true
end
local function flushQuickCast()
 local q=quickPlan;if not q then return end
 local p=Players.LocalPlayer;local m=p.Character;local now=workspace:GetServerTimeNow()
 local hp=if m then m:FindFirstChildOfClass("Humanoid") else nil
 if m~=q.model or not m or not hp or hp.Health<=0 or now-q.sentAt>4 or Gui.MenuIsOpen or Input:GetFocusedTextBox()
  or p:GetAttribute("ShopOpen")==true or p:GetAttribute("StatsOpen")==true or p:GetAttribute("HeroSelectionOpen")==true
  or (m:GetAttribute("SageTechniquesReady")==true)~=q.sage or (m:GetAttribute("KcmRasenganGranted")==true)~=q.kcm then clearUpgrades();return end
 if pendingId>0 then if now-pendingAt>1.5 then clearUpgrades();reject("Нет ответа на подготовку") end;return end
 if q.awaiting then
  if tostring(m:GetAttribute("RasenganVariant"))~=q.awaiting or m:GetAttribute("NarutoCastId")~=q.castId then
   if now-q.sentAt>1.5 then clearUpgrades() end;return
  end
  q.awaiting=nil
 end
 if #q.steps==0 then quickPlan=nil;Controller.Changed:Fire();return end
 if now-q.sentAt<.36 then return end
 local id=q.steps[1]
 if id~="Rasengan" and m:GetAttribute("NarutoCastId")~=q.castId then clearUpgrades();return end
 if QuickRules.isKcmFinish(id) or QuickRules.isAimStep(id) then
  if m:GetAttribute("RasenganPhase")=="Consumed" then clearUpgrades();return end
  if m:GetAttribute("RasenganHeld")~=true then return end
  if m:GetAttribute("RasenganPhase")~="Holding" or now<((m:GetAttribute("RasenganReadyAt") or 0) :: number) then return end
  -- The server may replicate the ready charge just before releasing its preparation stun.
  if m:GetAttribute("CombatState")=="Stunned" then return end
  if QuickRules.isAimStep(id) then
   quickPlan=nil
   if not selectingCommand then
    if q.touch and Input.PreferredInput==Enum.PreferredInput.Touch then
     if Controller.BeginTarget(id) then
      local point=Targeting.TouchPoint(id,q.delta)
      if point then Controller.ConfirmTarget(point) end
     end
    elseif p:GetAttribute("AbilityFamily")=="NarutoRasengan" then Controller.BeginTarget(id) end
   end
   return
  end
 end
 if QuickRules.isKcmFinish(id) and #q.steps==1 then
  local target=q.target
  quickPlan=nil
  if target then
   local humanoid=target:FindFirstChildOfClass("Humanoid")
   if not target:IsDescendantOf(workspace) or not humanoid or humanoid.Health<=0 then reject("Цель потеряна");return end
  end
  dispatch(id,target)
  return
 end
 if dispatch(id,nil) then table.remove(q.steps,1);q.awaiting=QuickRules.variant(id,q.sage,q.kcm);q.sentAt=now
 else clearUpgrades() end
end
function Controller.ThrowEquipped(model: Model): boolean
	return SageRules.isShuriken(tostring(model:GetAttribute("RasenganVariant")))
		and (model:GetAttribute("SageTechniquesReady") == true or model:GetAttribute("KcmRasenganGranted") == true)
end

function Controller.TryThrowRasenshuriken(point:Vector2?): boolean
 if quickPlan then return true end
 local model=Players.LocalPlayer.Character
 if not model or not Controller.ThrowEquipped(model) then return false end
 if model:GetAttribute("RasenganPhase")~="Holding" then return true end
 if not point and Input.PreferredInput==Enum.PreferredInput.Touch then return not reject("Нет цели в выбранном направлении") end
 local target,reason=Targeting.Evaluate("RasenshurikenThrow",point)
 if not target then reject(reason or "Выберите врага");return true end
 dispatch("RasenshurikenThrow",target)
 return true
end
-- The selector only commits on release. Use the normal validation, target
-- confirmation and multi-step cast paths, including their rejection messages.
function Controller.ReleaseTouch(id:string, quick:string?, command:string?, delta:Vector2?)
 if selectingCommand=="ObitoTravel" then
  if id=="ObitoTravel" then Controller.CancelCloneCommand() end
  return
 end
 Controller.CancelCloneCommand()
 if id=="Neji64" and not quick and not command then
  if not Controller.CheckCast(id) then return end
  local target=Targeting.TouchGrab(delta)
  if target then Controller.TryCast(id,target) else reject("Нет доступного противника в радиусе захвата") end
  return
 end
 if quick then
  if not Controller.QuickCast(quick) then return end
  if quickPlan and quickPlan.wanted==quick then
   quickPlan.touch=true
   quickPlan.delta=delta
  end
 elseif command then Controller.Command(command);return
 elseif not Controller.TryCast(id) then return end
 local aiming=Controller.SelectedAbility()
 if aiming and aiming~="ObitoTravel" then
  local point=Targeting.TouchPoint(aiming,delta)
  if point then Controller.ConfirmTarget(point) end
 end
end
local function flushUpgrades()
 local queue=upgrades; if not queue then return end
 local player=Players.LocalPlayer; local model=player.Character; local now=workspace:GetServerTimeNow()
 local hp=if model then model:FindFirstChildOfClass("Humanoid") else nil
 if model~=upgradeCharacter or not model or not hp or hp.Health<=0 or model:GetAttribute("CombatDisabled")==true
  or Gui.MenuIsOpen or Input:GetFocusedTextBox() or player:GetAttribute("ShopOpen")==true or player:GetAttribute("StatsOpen")==true
  or (model:GetAttribute("KcmActive")==true and model:GetAttribute("KcmRasenganGranted")~=true) or model:GetAttribute("KuramaActive")==true
  or (model:GetAttribute("SagePhase")~=nil and model:GetAttribute("SagePhase")~="" and model:GetAttribute("SagePhase")~="Active") or UpgradeQueue.expired(queue,now) then
  clearUpgrades(); return
 end
 local cast=(model:GetAttribute("NarutoCastId") or 0) :: number
 -- A base request creates the next cast; replication can precede or trail Result.
 if queue.awaiting=="Rasengan" and cast==queue.castId-1 then return end
 if not UpgradeQueue.observe(queue,cast,tostring(model:GetAttribute("RasenganVariant")),
  (model:GetAttribute("RasenganVariantUntil") or 0) :: number,now) then clearUpgrades(); return end
 if pendingId>0 then return end
 local nextId=UpgradeQueue.next(queue,now); if not nextId then return end
 local reason=Controller.AbilityUnavailable(nextId)
 if reason or Controller.Remaining(nextId)>0 then clearUpgrades(); reject(reason or "Способность восстанавливается"); return end
 if dispatch(nextId,nil) then UpgradeQueue.sent(queue,nextId,now) else clearUpgrades() end
end
function Controller.GetMessage(): string
 local model=Players.LocalPlayer.Character
 if lastReason~="" then return lastReason end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Obito" then return Obito.ControlsHint end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Itachi" then return "1 — Катон · 2 — Гендзюцу · 3 — Глаз · 4 — Подмена · 5 — Вороны · 6 — Мангэкё · 7 — Сусаноо" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Zabuza" then return "1 — клоны · 2 — захват · 3 — туман / исчезнуть · 4 — дракон · 5 — водоворот · 6 — демон" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Neji" then return "1 — Кайтен · 2 — Кушо · 3 — Бьякуган · Колесо ↑ вдаль / ↓ вокруг · 4/6 — ладони · 5 — блок · 7 — Хасангеки" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Guy" then return "1 — Сенпу · 2 — нунчаки · 3 — Нингаме · 4 — врата · 5–7 — техники врат" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Madara" then return "3 — глаз · 1, 2, 4, 5 — книги техник" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Nagato" then return "1–6 — группы техник" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Kakashi" then return "2 — Шинджу · 3 — захват · 4 — Паккун · 5 — глаз · 6 — техники глаза" end
 if quickPlan then return "Готовлю "..Config.Abilities[quickPlan.wanted].Name.."…" end
 if model and model:GetAttribute("RasenganHeld")==true then
  local variant=tostring(model:GetAttribute("RasenganVariant"))
  if model:GetAttribute("RasenganPhase")=="Preparing" then return string.format("Подготовка · %.1f с",math.max(0,((model:GetAttribute("RasenganReadyAt") or 0) :: number)-workspace:GetServerTimeNow())) end
  if SageRules.isShuriken(variant) then return if model:GetAttribute("SageTechniquesReady")==true or model:GetAttribute("KcmRasenganGranted")==true then "Расенсюрикен · наведите прицел на врага и нажмите ЛКМ" else "Расенсюрикен · ЛКМ — удар вблизи" end
  return "Расенган готов · ЛКМ — удар вблизи"
 end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Sasuke" and model and ((model:GetAttribute("SusanooForm") or 0) :: number)>=3 then return "Сусаноо · 1 — Чидори · 2 — Кирин · 3 — Энтон · 4 — магатама · 5 — выход" end
 if Players.LocalPlayer:GetAttribute("HeroId")=="Sasuke" then return "1 — молния · 2 — катон · 3 — Аода · 4 — Шаринган · 5 — техники глаз" end
 return "1 — Расенганы · 2 — клоны · 3 — Гамакичи · 4 — мудрец · 5 — Курама"
end
function Controller.GetFormStatus(): string
 local model=Players.LocalPlayer.Character; if not model then return "" end
 if model:GetAttribute("HeroId")=="Itachi" then
  if model:GetAttribute("ItachiDecoy") then return "4 · Взорвать подмену" end
  if model:GetAttribute("ItachiEye") then return if model:GetAttribute("ItachiMS") then "Мангэкё" else "Шаринган" end
  return "Глаз закрыт"
 end
 if model:GetAttribute("HeroId")=="Neji" then
  local mode=if model:GetAttribute("NejiForward") then "вперёд" else "вокруг"
  return (if model:GetAttribute("NejiEye") then "Бьякуган · " else "Обзор · ")..mode
 end
 if model:GetAttribute("HeroId")=="Guy" then
  local gate=(model:GetAttribute("GuyGate") or 0) :: number
  if gate==0 then return "" end
  local left=((model:GetAttribute("GuyGateUntil") or 0) :: number)-workspace:GetServerTimeNow()
  return ("Врата %s · %d с"):format(Guy.Gates[gate],math.max(0,math.ceil(left)))
 end
 if model:GetAttribute("HeroId")=="Madara" or model:GetAttribute("HeroId")=="Nagato" or model:GetAttribute("HeroId")=="Obito" then return "" end
 if model:GetAttribute("HeroId")=="Sasuke" then
  local now=workspace:GetServerTimeNow()
  if ((model:GetAttribute("SasukeFireUntil") or 0) :: number)>now then return "Огненная техника • стоите на месте, кнопка техники — отмена" end
  if ((model:GetAttribute("AmaterasuControlUntil") or 0) :: number)>now then return "Управление Аматерасу • E и новая цель" end
  if model:GetAttribute("ChidoriHeld")~=true then return "" end
  if ((model:GetAttribute("ChidoriReadyAt") or 0) :: number)>now then return "Чидори формируется" end
  return "Чидори в руке • первое попадание ЛКМ расходует заряд"
 end
 local chakra=model:GetAttribute("KuramaChakra"); if typeof(chakra)~="number" then return "" end
 local now=workspace:GetServerTimeNow()
 local layers={}
 if model:GetAttribute("KuramaActive")==true then
  table.insert(layers,string.format("Форма Курамы %.0fс",math.max(0,((model:GetAttribute("KuramaExpiresAt") or now) :: number)-now)))
 elseif model:GetAttribute("KcmActive")==true then
  local rank=model:GetAttribute("KcmRank")
  table.insert(layers,if rank==3 then "Рикудо" elseif rank==2 then "KCM II" else "KCM I")
 end
 if model:GetAttribute("SagePhase")=="Active" then
  local remaining=math.max(0,((model:GetAttribute("SageExpiresAt") or now) :: number)-now)
  table.insert(layers,string.format(if model:GetAttribute("SageTechniquesReady")==true then "Мудрец %.0f с" else "Бонусы мудреца %.0f с",remaining))
 elseif model:GetAttribute("SagePhase")=="Preparing" then table.insert(layers,"Сбор природной энергии") end
 return table.concat(layers," • ")
end
function Controller.Start()
	if remote then return end
	Rounds.Watch(function() pendingId = 0; pendingAbility=nil; clearUpgrades(); corrections = {}; correctionModel = nil; Controller.CancelCloneCommand(); Controller.Changed:Fire() end)
	local event = ReplicatedStorage:WaitForChild("HeroAbility", 15); assert(event and event:IsA("RemoteEvent"), "HeroAbility missing")
	remote = event; VFX.Start()
	RunService.Heartbeat:Connect(function()
  flushQuickCast();flushUpgrades()
  if heldEntry then
   local c=heldEntry
   if c~=Players.LocalPlayer.Character or not Input:IsKeyDown(Enum.KeyCode.E) or workspace:GetServerTimeNow()-pendingAt>3 then
    heldEntry=nil
   elseif c:GetAttribute("ObitoDimension") and c:GetAttribute("ObitoKamuiEntry") and pendingId==0 then
    heldEntry=nil
    Controller.BeginTarget("ObitoTravel")
   end
  end
  if selectingCommand=="ObitoTravel" then
   local c=Players.LocalPlayer.Character
   if not c or not c:GetAttribute("ObitoDimension") then Controller.CancelCloneCommand(); return end
   if pendingAbility=="ObitoTravel" then
    if workspace:GetServerTimeNow()-pendingAt<1.5 then lastReason="Выход из Камуи…"; return end
    pendingId=0;pendingAbility=nil;reject("Нет ответа. Выберите точку снова")
   end
  end
		if selectingCommand then
   local blocked=aimReason(selectingCommand)
   if blocked then Controller.CancelCloneCommand(); reject(blocked)
   else
    local reason=Targeting.Preview(selectingCommand)
    lastReason=if selectingCommand=="ObitoTravel" then Travel.hint(reason)
     elseif Input.PreferredInput==Enum.PreferredInput.Touch then Targeting.Caption(selectingCommand).." · коснитесь поля"
     elseif reason then reason.." · ПКМ — отмена" else Targeting.Caption(selectingCommand)..(if quickKey then " · ЛКМ — рывок · ПКМ — отмена" else " · ЛКМ — применить · ПКМ — отмена")
   end
  end
	end)
	event.OnClientEvent:Connect(function(message: any)
		if not Rounds.Accepts(message.roundId) then return end
		if message.kind == "DamageFeedback" then Feedback.DamageFeedback(message); return end
		if message.kind ~= "Result" then VFX.Event(message); return end
		if message.character ~= Players.LocalPlayer.Character or message.requestId ~= pendingId then return end
		if message.accepted then Lesson.observe("Cast") end
		if message.accepted and typeof(message.direction) == "Vector3" then
			Camera.FaceCast(message.character, message.direction)
		end
		if not message.accepted then heldEntry=nil end
		if message.accepted and pendingAbility=="ObitoTravel" and selectingCommand=="ObitoTravel" then finishSelection() end
		pendingId = 0; pendingAbility=nil; if not message.accepted then clearUpgrades() end; correctionModel = message.character; corrections = message.ready; correctionRefreshAt=message.refreshAt; correctionUntil = workspace:GetServerTimeNow() + 1.5
		local reasons: { [string]: string } = { Window="Окно усиления закрыто", Rank="Нужен следующий ранг Расенгана", FormAdapterUnverified="Усиления доступны в обычной форме", Unlearned="Способность не изучена", Rikudo="Нужен активный Рикудо", Hagoromo="Требуется дар Хагоромо", Chakra="Недостаточно чакры Курамы", Form="Недоступно в текущей форме", Range="Слишком далеко", Blocked="Путь перекрыт", Ground="Выберите устойчивую поверхность", Busy = "Дождитесь завершения действия", Cooldown = "Способность восстанавливается",
			OutOfSight = "Цель вне поля зрения команды", Unavailable = "Сейчас недоступно", RateLimited = "Слишком часто", Replay = "Запрос уже обработан", Mana = "Недостаточно маны",
			Level = "Требуется уровень 4", Target = "Выберите доступного врага", Stunned="Вы под контролем", Unsupported = "Ещё не доступно", UnsupportedTarget = "Эта ветка ещё не доступна" }
		if not message.accepted then
			reject(reasons[message.reason] or (if typeof(message.reason)=="string" and string.find(message.reason,"[^%w]") then message.reason else "Запрос отклонён"))
			return
		end
		lastReason="";rejection=nil
		Controller.Changed:Fire()
	end)
	Players.LocalPlayer.CharacterAdded:Connect(function() pendingId = 0; pendingAbility=nil; clearUpgrades(); corrections = {}; correctionModel = nil; Controller.CancelCloneCommand() end)
 Camera.TravelTap.Event:Connect(function(point:Vector2?)
  if selectingCommand=="ObitoTravel" and Camera.IsTraveling() and Camera.CanAim() then Controller.ConfirmTarget(point) end
 end)
 Input.InputBegan:Connect(function(input,processed)
  if input.KeyCode==Enum.KeyCode.Escape or input.UserInputType==Enum.UserInputType.MouseButton2 then clearUpgrades() end
  if selectingCommand and input.KeyCode==Enum.KeyCode.Escape then Lesson.observe("Cancel");Controller.CancelCloneCommand();Controller.Changed:Fire();return end
  if processed or Input:GetFocusedTextBox() or Gui.MenuIsOpen then return end
  -- CameraController owns the entire drag/tap sequence while choosing the exit.
  if selectingCommand=="ObitoTravel" and input.UserInputType~=Enum.UserInputType.MouseButton2 then return end
  if input.UserInputType==Enum.UserInputType.Touch then
   local item=Throw.selected()
   local player=Players.LocalPlayer
   if not (item or selectingCommand) or player:GetAttribute("TouchSkillHeld") or player:GetAttribute("MeleeButton") then return end
   if not Pointer.worldClick(processed,input.Position) then return end
   Camera.ConsumeTouch(input)
   local point=Vector2.new(input.Position.X,input.Position.Y)
   if selectingCommand then Controller.ConfirmTarget(point)
   elseif item then Throw.cast(item,false,point) end
   return
  end
  if selectingCommand then
   if input.UserInputType==Enum.UserInputType.MouseButton2 then Lesson.observe("Cancel");Controller.CancelCloneCommand();Controller.Changed:Fire();return end
   if input.UserInputType==Enum.UserInputType.MouseButton1 then
    if not Pointer.worldClick(processed,input.Position) then return end
    Controller.ConfirmTarget()
   end
  end
 end)
 Input.InputEnded:Connect(function(input)
  if input.KeyCode==Enum.KeyCode.E then heldEntry=nil end
 end)
 Input.WindowFocusReleased:Connect(function() clearUpgrades(); Controller.CancelCloneCommand() end)
 Players.LocalPlayer.CharacterRemoving:Connect(function() clearUpgrades(); Controller.CancelCloneCommand() end)
end
return Controller
