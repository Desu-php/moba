--!strict
-- The village panel and the results card share one private server snapshot.
local I18n = require(script.Parent.Parent.Localization)
local View = require(script.Parent.MobaHUDView)
local Heroes = require(game:GetService("ReplicatedStorage").Shared.Config.HeroConfig).Heroes
local xy, rgb = UDim2.fromOffset, Color3.fromRGB
local jade = rgb(135,229,180)
local muted = rgb(164,187,208)
local colors = { [0]=View.Brass, rgb(153,192,215), jade, rgb(104,193,250), rgb(200,160,250),
	rgb(242,131,125), rgb(255,212,114), rgb(122,233,206), rgb(150,209,255), rgb(255,142,74) }
local Account = {jade=jade, muted=muted, snapshot={status="Loading"} :: any}

function Account.hero(id:string):string
	local h = Heroes[id]
	return if h then h.Name:split(" · ")[1] else "—"
end

function Account.label(parent:Instance, id:string, value:string, x:number, y:number, w:number, h:number, size:number, tint:Color3?, center:boolean?):TextLabel
	local label = View.label(parent,id,xy(w,h),xy(x,y),size)
	label.TextColor3 = tint or View.Text
	label.Font = if size>=16 then Enum.Font.GothamBold else Enum.Font.GothamMedium
	if not center then label.TextXAlignment = Enum.TextXAlignment.Left end
	View.fit(label,size)
	I18n.set(label,value)
	return label
end

function Account.bar(parent:Instance, x:number, y:number, width:number, xp:number, need:number, tint:Color3)
	local track = View.frame(parent,"Track",xy(width,5),xy(x,y))
	track.BackgroundColor3 = rgb(58,74,91)
	View.round(track)
	local fraction = if need<=0 then 1 else math.clamp(xp/need,0,1)
	local fill = View.frame(track,"Fill",xy(width*fraction,5),xy(0,0))
	fill.BackgroundColor3 = tint
	View.round(fill)
end

-- Procedural crest. Rank changes the outer marks, hero changes their orientation.
-- The centre stays reserved for the account or mastery level, even in narrow UI.
function Account.seal(parent:Instance, item:any, value:number?, x:number, y:number, diameter:number)
	local tier = if item then item.tier else 0
	local color = colors[tier] or View.Brass
	local disc = View.frame(parent,"Seal",xy(diameter,diameter),xy(x,y))
	disc.BackgroundColor3 = View.Ink:Lerp(color,.12)
	View.round(disc)
	View.rim(disc,color,1.5)
	local ring = View.frame(disc,"Ring",UDim2.fromScale(.75,.75),UDim2.fromScale(.125,.125))
	ring.BackgroundColor3 = View.Ink
	View.round(ring)
	View.rim(ring,color,1).Transparency = .36
	local phase = if item and item.hero then ((string.byte(item.hero,1) or 0)+(string.byte(item.hero,2) or 0))*.3 else 0
	local marks = if tier==0 then 4 elseif tier<=6 then tier+2 else ({3,6,5})[tier-6]
	for i=1,marks do
		local angle = 2*math.pi*i/marks+phase
		local length = if tier<7 then .085 else .15
		local mark = View.frame(disc,"Mark",UDim2.fromScale(.08,length),
			UDim2.fromScale(.5+.43*math.cos(angle),.5+.43*math.sin(angle)))
		mark.BackgroundColor3 = color
		mark.AnchorPoint,mark.Rotation = Vector2.new(.5,.5),math.deg(angle)+(if tier<7 then 45 else 90)
	end
	-- Wind and ice have no reliable font glyphs on mobile.
	if not value and (tier==7 or tier==8) then
		for i=-1,1 do
			local wind = tier==7
			local line = View.frame(disc,"Stroke",UDim2.fromScale(if wind and i~=0 then .32 else .46,.06),
				UDim2.fromScale(.5,if wind then .5+i*.115 else .5))
			line.AnchorPoint = Vector2.new(.5,.5)
			line.Rotation = if wind then -12 else i*60+30
			line.BackgroundColor3 = color
			View.round(line)
		end
		return
	end
	local symbol = if value then tostring(value) elseif tier==9 then "▲" else "◆"
	Account.label(disc,"Level",symbol,diameter*.15,diameter*.17,diameter*.7,diameter*.66,21,color,true)
end

function Account.untilLevel(row:any):string
	return if row.need==0 then "Максимальный уровень" else string.format("До следующего уровня: %d опыта",row.need-row.xp)
end

function Account.untilReward(row:any):string
	return if row.nextReward then string.format("До награды: %d опыта",row.toReward) else "Максимальный уровень"
end

function Account.result(snapshot:any, roundId:number):any
	local result = snapshot.result
	return if snapshot.status=="Ready" and result and result.roundId==roundId then result else nil
end

function Account.summary(snapshot:any, result:any):string
	if not result and snapshot.retrying then return "Повторяем сохранение…" end
	if snapshot.status=="Unavailable" then return "Профиль недоступен" end
	if not result then return "Сохранение…" end
	if not result.eligible then return "Без наград" end
	return "Опыт аккаунта".." +"..result.accountXP.."   ·   ".."Мастерство".." +"..result.heroXP.."   ·   ".."Жетоны".." +"..result.coins
		.."\n"..snapshot.rank.."   ·   "..snapshot.level.."   ·   "..Account.untilLevel(snapshot)
end

-- Draw on snapshot/width changes only. Leave rematch and exit buttons outside the scroll.
function Account.receipt(area:ScrollingFrame, width:number, snapshot:any, result:any)
	area:ClearAllChildren()
	local y,w = 0,width-10
	local function line(id:string, left:string, right:string, tint:Color3)
		Account.label(area,id,left,3,y,w*.48,23,16,tint)
		Account.label(area,"Detail",right,w*.49,y,w*.51,23,14,View.Text).TextXAlignment=Enum.TextXAlignment.Right
		y+=26
	end
	line("Account",snapshot.rank.."  ·  "..snapshot.level,Account.untilLevel(snapshot),View.Gold)
	Account.bar(area,3,y,w-3,snapshot.xp,snapshot.need,View.Gold)
	y+=10
	for _,row in snapshot.heroes do
		if row.hero==result.hero then
			line("Mastery",Account.hero(row.hero).."  ·  "..row.level,Account.untilReward(row),jade)
			Account.bar(area,3,y,w-3,row.xp,row.need,jade)
			y+=10
			break
		end
	end
	local gain="За матч".." +"..result.completion.."   ·   ".."Вклад".." +"..result.contribution
	if result.victory>0 then gain ..= "   ·   ".."ПОБЕДА".." +"..result.victory end
	Account.label(area,"Gain",gain,3,y,w-3,25,15,View.Text)
	y+=26
	local contribution = "Помощь".." "..result.assists.."   ·   ".."Соперники".." "..result.distinct
	if result.objectives>0 or result.defense>0 then
		contribution ..= "   ·   ".."Цели".." "..result.objectives.."   ·   ".."Защита".." "..result.defense
	end
	Account.label(area,"Actions",contribution,3,y,w-3,25,15,muted)
	y+=28
	if #result.milestones>0 or #result.unlocks>0 then
		Account.label(area,"Heading","Награды за матч",3,y,w-3,24,16,View.Gold)
		y+=26
	end
	if #result.milestones>0 then
		line("Milestones","Печати",Account.hero(result.hero).."   "..table.concat(result.milestones,"  ·  "),View.Gold)
	end
	for _,name in result.unlocks do
		Account.label(area,"Reward","✓   "..name,3,y,w-3,32,15,jade).TextWrapped=true
		y+=33
	end
	area.CanvasSize=xy(0,y)
end

return Account
