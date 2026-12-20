--!strict
-- One lightweight local rig per nearby animal. Only the invisible server rig participates in combat.
local config = require(game.ReplicatedStorage.Shared.Config.JungleConfig)
local profiles = config.Profiles
local V, At, Turn = Vector3.new, CFrame.new, CFrame.Angles
local sides = {-1, 1}
local ink, ivory, amber = 0x241D2A, 0xFFE7B5, 0xFFCE42

local function skin(model: Model, root: BasePart, kind: string)
	local art = Instance.new("Folder")
	art.Name = "Wildlife"
	art.Parent = model
	local small = model:GetAttribute("PackSlot") ~= 1
	local scale = if small then .68 else profiles[kind].scale
	local parts: {BasePart} = {}
	local bones: {{cf:CFrame, role:string, id:number}} = {}
	local function shape(cf:CFrame, dim:Vector3, color:number, role:string?, id:number?)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Material = if color == amber then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Size = dim * scale
		part.Color = Color3.fromHex(string.format("%06x", color))
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.CastShadow = not small and dim.Magnitude > 1.8
		part.CFrame = root.CFrame
		part.Parent = art
		table.insert(parts, part)
		table.insert(bones, {cf=At(cf.Position*scale)*cf.Rotation, role=role or "", id=id or 0})
		return part
	end
	local function eyes(x:number, y:number, z:number, w:number)
		for _,s in sides do
			shape(At(s*x,y,z)*Turn(0,-s*.32,s*.26), V(w,.64*w,.48*w), amber, "head")
			if not small then shape(At(s*x,y,z-w*.21), V(w*.25,w*.54,w*.17), ink, "head") end
		end
	end
	local function lash(y:number, z:number, width:number, color:number)
		local part = shape(At(0,y,z), V(width,width,.1), color, "lash")
		part.Transparency = 1
		part.CastShadow = false
	end

	if kind == "Leech" then
		-- A muscular arched body with an annular sucker and three tooth plates.
		for j=0,7 do
			local width = 1.46-.014*(j-2)^2
			shape(At(0,.58+1.06*math.exp(-j*.65),-1.4+j*.5)*Turn(.58/(j+1),0,0),
				V(width,width,1.18), if j%2==1 then 0x542442 else 0x7C3955, "segment",j)
		end
		shape(At(0,1.64,-1.84),V(1.65,1.62,.66),0xCF6258,"head")
		shape(At(0,1.64,-1.97),V(1.34,1.32,.61),0x350F2A,"head")
		for j=1,3 do
			shape(At(0,1.64,-2.24)*Turn(0,0,math.rad(120*j))*At(0,.39,0),
				V(.27,.47,.16),ivory,"head")
		end
	elseif kind == "Centipede" then
		for j=0,8 do
			local z = -1.75+j*.56
			local y = .56+1.13*math.exp(-j*.81)
			local w = 1.44-.009*j*j
			shape(At(0,y,z)*Turn(.72/(j+1),0,0),V(w,1,.99),
				if j==0 then 0xB13F27 elseif j%2==1 then 0x292333 else 0x503140,"segment",j)
			if j>0 then
				for _,s in sides do
					shape(At(.68*s*w,y*.51,z)*Turn(0,s*.4,-s*.48),V(1.25,.21,.23),0xD3772D,"foot",s*j)
				end
			end
		end
		for _,s in sides do
			shape(At(s*.42,1.46,-2.28)*Turn(.22,s*-.38,0),V(.22,.32,.91),ivory,"head")
			shape(At(s*.68,2.23,-1.94)*Turn(-.42,0,-s*.55),V(.13,1.55,.13),0xCC5729,"head")
		end
		eyes(.37,1.82,-2.12,.32)
	elseif kind == "Toad" then
		local moss, jade = 0x476740, 0x7B9B48
		shape(At(0,1.25,.25),V(3.46,2.45,3.3),moss)
		shape(At(0,1.17,-.6),V(2.82,2.06,2.18),ivory)
		shape(At(0,2.08,-.75),V(3.66,1.62,2.57),jade,"head")
		shape(At(0,1.89,-1.16),V(3.15,.21,1.92),ink,"head")
		shape(At(0,1.71,-1.12),V(3.19,.43,1.93),ivory,"head")
		for _,s in sides do
			shape(At(s*1.01,2.75,-1.03),V(1.15,1.2,1.22),moss,"head")
			shape(At(s*1.01,2.81,-1.51),V(.86,.78,.39),amber,"head")
			shape(At(s*1.01,2.83,-1.68),V(.65,.19,.12),ink,"head")
			shape(At(s*1.51,2.22,-1.34)*Turn(.1,-s*.68,0),V(.71,.28,.25),0xBA5631,"head")
			shape(At(s*1.61,1,.83)*Turn(.49,0,s*.28),V(1.64,1.93,2.31),jade,"leg",-s)
			shape(At(s*1.26,.99,-.98)*Turn(-.33,0,s*.23),V(.73,1.93,.82),moss,"leg",s)
			for j=-1,1 do
				shape(At(s*1.46+j*.28,.22,-1.64)*Turn(0,-j*.37,0),V(.33,.32,1.11),jade,"leg",s)
			end
			for j=1,3 do
				shape(At(.7*s,2.49-j*.14,j*.41),V(.42,.35,.4),moss)
			end
		end
		lash(1.87,-2,.31,0xEC6381)
	elseif kind == "Tiger" then
		local coat = 0xEA872C
		shape(At(0,1.79,0),V(2.05,1.94,4.19),coat)
		shape(At(0,1.97,-1.18),V(2.37,2.34,2.1),coat)
		shape(At(0,2.42,-1.99),V(2.39,2.08,1.96),coat,"head")
		for _,s in sides do
			shape(At(.8*s,3.21,-1.81),V(.73,.83,.42),ink,"head")
			shape(At(.8*s,3.25,-1.96),V(.41,.48,.25),ivory,"head")
			shape(At(.77*s,2.12,-2.37)*Turn(0,-s*.53,0),V(.92,.94,.7),ivory,"head")
			shape(At(.31*s,2.16,-2.85),V(.83,.66,.64),ivory,"head")
			shape(At(.49*s,1.86,-2.98),V(.16,.55,.18),ivory,"head")
			for j=1,2 do
				shape(At(s*.94,2.18+j*.28,-2.45)*Turn(0,-s*.59,s*.23),V(.79,.16,.24),ink,"head")
			end
			for j=0,3 do
				shape(At(s*(if j==0 then 1.01 else .85-j*.041),2.22,-1.16+j*.73)*Turn(.22*(-1)^j,0,s*.54),
					V(.32,1.56,.24),ink)
			end
			for _,k in sides do
				local role = if k==-1 and s==1 then "paw" else "leg"
				shape(At(.73*s,1.15,k*1.31),V(.83,2.02,1.03),coat,role,s*k)
				shape(At(.73*s,.32,k*1.31-.24),V(.84,.6,1.13),ivory,role,s*k)
			end
		end
		for j=0,2 do
			shape(At(0,3.44-j*.14,-2.08-j*.26)*Turn(-.44,0,0),V(.81-j*.17,.14,.19),ink,"head")
		end
		shape(At(0,2.38,-3.09),V(.49,.32,.25),ink,"head")
		eyes(.54,2.61,-2.84,.43)
		for j=1,7 do
			shape(At(0,1.69+.033*j*j,1.58+.39*j)*Turn(-j*.13,0,0),
				V(.34,.34,.74),if j%2==0 then coat else ink,"tail",j)
		end
	elseif kind == "Spider" then
		local shell = if small then 0x735166 else 0x4C2F53
		shape(At(0,1.59,.8),V(2.7,2.28,3.22),shell)
		for _,s in sides do
			shape(At(.46*s,2.57,.86)*Turn(0,-s*.53,-s*.32),V(.49,.32,1.64),0xF24C3C)
			for j=1,4 do
				local z = j*.72-1.85
				shape(At(1.53*s,1.56,z)*Turn(0,-s*z*.24,s*.54),V(2.17,.36,.39),shell,"leg",j*s)
				shape(At(2.78*s,1.04,z*1.4)*Turn(z*.19,0,s*.37),V(.32,2.39,.34),ink,"leg",j*s)
			end
			shape(At(.39*s,.81,-1.79)*Turn(.31,0,-.35*s),V(.24,.9,.29),ivory,"head")
		end
		shape(At(0,1.24,-1),V(2,1.4,1.91),ink,"head")
		eyes(.34,1.39,-1.91,.44)
		eyes(.68,1.59,-1.56,.25)
		lash(1.07,-1.91,.14,0xF2F6FF)
	elseif kind == "Viper" or kind == "CaveSerpent" then
		local boss = kind=="CaveSerpent"
		local scales = if boss then 0x473359 else 0x377A51
		local band = if boss then 0xD59452 else 0xA4C54F
		local lift = if boss then .92 else 0
		for j=0,11 do
			local width = 1.52-j*.098
			shape(At(0,math.max(width*.47,2.31+lift-j*.55),-1.1+j*.53),
				V(width,width+.12,1.23),if j%3==1 then band else scales,"coil",j)
		end
		shape(At(0,2.6+lift,-1.75),V(2,1.25,2),scales,"head")
		shape(At(0,2.24+lift,-2.06),V(1.75,.57,1.62),ivory,"head")
		for _,s in sides do
			if boss then
				shape(At(s*.81,2.69,-.91)*Turn(0,s*.26,-s*.41),V(1.5,3.09,.83),scales,"head")
				shape(At(s*1.1,3.09,-1.3)*Turn(0,s*.28,-s*.42),V(.6,1.46,.19),band,"head")
				shape(At(s*1.12,3.21,-1.4)*Turn(0,s*.28,-s*.42),V(.32,.67,.12),ink,"head")
			end
			shape(At(s*.48,1.99+lift,-2.59)*Turn(-.17,0,s*.16),V(.19,.84,.2),ivory,"head")
			shape(At(s*.61,2.93+lift,-2.37)*Turn(0,-s*.48,s*.27),V(.87,.17,.42),scales,"head")
		end
		eyes(.6,2.78+lift,-2.46,.42)
	elseif kind == "Gorilla" then
		local fur, grey, muzzle = 0x423848, 0x847581, 0x685668
		shape(At(0,2.69,.22)*Turn(-.32,0,0),V(3.59,3.64,2.79),fur)
		shape(At(0,3.51,.45),V(4.47,2.69,2.58),grey)
		shape(At(0,2.89,-.92),V(3.06,2.31,1.22),muzzle)
		shape(At(0,4.36,-.88),V(2.48,2.73,2.18),fur,"head")
		shape(At(0,4.47,-1.64),V(2.09,1.68,.97),ink,"head")
		shape(At(0,3.89,-1.97),V(1.92,1.24,1.22),muzzle,"head")
		shape(At(0,3.74,-2.42),V(1.46,.29,.47),ink,"head")
		shape(At(0,4.17,-2.38),V(1.04,.58,.67),fur,"head")
		eyes(.48,4.62,-2.06,.4)
		for _,s in sides do
			shape(At(s*.22,4.2,-2.69),V(.23,.19,.16),ink,"head")
			shape(At(s*.55,4.81,-2)*Turn(0,-s*.23,s*.24),V(1.24,.32,.56),grey,"head")
			shape(At(s*1.14,4.41,-1.02),V(.58,.71,.37),muzzle,"head")
			shape(At(s*.6,3.8,-2.54)*Turn(0,0,s*.17),V(.19,.48,.2),ivory,"head")
			shape(At(s*.91,1.27,.88)*Turn(.37,0,0),V(1.59,2.43,1.8),fur,"leg",s)
			shape(At(s*.94,.42,.65),V(1.33,.82,2.07),ink,"leg",s)
			shape(At(s*2.05,3.4,-.22),V(2.21,2.38,2.48),grey,"arm",s)
			shape(At(s*2.43,2.73,-.65)*Turn(.25,0,s*.36),V(1.86,2.64,1.89),fur,"arm",s)
			shape(At(s*2.73,1.69,-1.15)*Turn(.59,0,0),V(1.78,2.5,1.81),fur,"arm",s)
			shape(At(s*2.63,.79,-1.96),V(1.69,1.49,1.56),ink,"arm",s)
			for j=-1,1 do
				shape(At(s*2.63+j*.43,.58,-2.46),V(.55,1.1,.59),muzzle,"arm",s)
			end
		end
	end

	local frames: {CFrame} = table.create(#parts, CFrame.identity)
	local phase = root.Position.X % 6
	local function offset(x:number,y:number,z:number): CFrame
		return At(x*scale,y*scale,z*scale)
	end
	return function(now:number, dt:number)
		local speed = math.min(1, root.AssemblyLinearVelocity.Magnitude/8)
		phase += dt*(2+speed*10)
		-- Pull back before contact. Only a confirmed hit extends the tongue/web.
		local untilAt = model:GetAttribute("CampWindupUntil")
		local windup = if typeof(untilAt)=="number" then math.clamp(1-(untilAt-now)/config.Windup,0,1) else 0
		local brace = math.sin(math.pi * windup)
		local lunge = math.clamp((windup-.58)/.42,0,1)
		local elapsed = now-((model:GetAttribute("StrikeAt") or 0) :: number)
		local hit = 1-math.clamp(elapsed/.32,0,1)
		local extension = math.max(lunge,hit) - .5*brace
		local step = math.abs(math.sin(phase))
		local hop = if kind=="Toad" then .49 else .11
		local body = root.CFrame*At(0,-3,0)*offset(0,.045*math.sin(phase)+speed*hop*step-.14*brace,-extension*.29)
		local head = offset(0,-extension*.18,-extension*.46)*Turn(.18*brace,0,0)
		for i,b in bones do
			local cf, id = b.cf, b.id
			if b.role=="leg" or b.role=="paw" then
				local swing = math.sin(phase+math.abs(id)*1.7)*math.sign(id)*speed
				cf = offset(0,math.max(0,swing)*.25,swing*.39)*cf*Turn(swing*.23,0,0)
				if b.role=="paw" then
					cf = offset(.73,1.98,-1.31)*Turn(extension*1.16,0,0)*offset(-.73,-1.98,1.31)*cf
				end
			elseif b.role=="head" then
				cf = head*cf
			elseif b.role=="arm" then
				local raise = extension - .6*brace
				local swing = speed*id*math.sin(phase)*.17
				cf = offset(0,3.4,-.22)*Turn(raise*.81+swing,0,0)*offset(0,-3.4,.22)*cf
			elseif b.role=="tail" then
				cf = offset(math.sin(phase*.62-id*.18)*id*.14,0,0)*cf
			elseif b.role=="coil" then
				cf = offset(math.sin(phase*.7-id*.7)*id*.099,-extension*.18,-extension*.46*math.max(0,1-id*.24))*cf
			elseif b.role=="segment" or b.role=="foot" then
				local j = math.abs(id)
				local wave = math.sin(phase-j*.88)
				if kind=="Leech" then
					cf = offset(0,.15*wave,-extension*.46*(1-j/8)+wave*.18)*cf
				else
					local stride = if b.role=="foot" then wave*math.sign(id)*speed else 0
					cf = offset(wave*j*.06,math.max(0,stride)*.23,stride*.36-extension*.46*math.max(0,1-j*.25))*cf
				end
			elseif b.role=="lash" then
				local p = parts[i]
				local length = math.max(.08,((model:GetAttribute("StrikeDistance") or 0) :: number)+cf.Z-.75*scale)*hit
				p.Transparency = if length>.06 then 0 else 1
				if length>.06 then
					p.Size = V(p.Size.X,p.Size.Y,length)
					cf = head*cf*At(0,0,-length*.5)
				end
			end
			frames[i] = body*cf
		end
		workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return skin
