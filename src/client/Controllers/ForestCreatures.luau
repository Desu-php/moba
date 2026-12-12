--!strict
-- Lightweight local skins. The server owns the humanoid, health and melee body.
local V,At,Turn=Vector3.new,CFrame.new,CFrame.Angles
local hues:{[string]:number}={Boar=0x754937,Wolf=0x667383,Spider=0x453452,Viper=0x489363,Spirit=0x6B5540,Golem=0x665C65,Elder=0x345C65,Beast=0x5D3156}
local function skin(model:Model,root:BasePart,kind:string)
	local art=Instance.new("Folder");art.Name="Wildlife";art.Parent=model
	local small=model:GetAttribute("PackSlot")~=1
	local size=if small then .68 elseif kind=="Beast" then 2.05 elseif kind=="Elder" then 1.9 elseif kind=="Spirit" or kind=="Golem" then 1.32 else 1
	local fur=hues[kind];local dark=0x282335;local bone=0xFFE6B1
	local eye=if kind=="Spirit" then 0x75FFE3 elseif kind=="Golem" or kind=="Spider" then 0xFF6443 else 0xFFD05A
	local parts:{BasePart}={}
	local motions:{{part:BasePart,base:CFrame,role:string,id:number}}={}
	local function shape(cf:CFrame,dim:Vector3,color:number,role:string?,id:number?,block:boolean?)
		local p=Instance.new("Part")
		p.Shape=if block then Enum.PartType.Block else Enum.PartType.Ball
		p.Material=if color==eye then Enum.Material.Neon elseif kind=="Golem" then Enum.Material.Slate else Enum.Material.SmoothPlastic
		p.Size=dim*size;p.Color=Color3.fromHex(string.format("%06x",color))
		p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=not small
		p.CFrame=root.CFrame;p.Parent=art
		table.insert(parts,p)
		table.insert(motions,{part=p,base=At(cf.Position*size)*cf.Rotation,role=role or "",id=id or 0})
	end
	local function eyes(z:number,y:number,x:number)
		for _,s in {-1,1} do
			shape(At(s*x,y,z)*Turn(0,-s*.32,s*.28),V(.36,.23,.17),eye,"head")
		end
	end
	local snake=kind=="Viper" or kind=="Elder"
	if snake then
		for j=0,10 do
			local width=1.44-j*.098
			shape(At(0,math.max(.36,2.3-j*.56),-1.1+j*.55),V(width,width+.12,1.22),if j%3==1 then 0xC3AA57 else fur,"coil",j)
		end
		shape(At(0,2.6,-1.75),V(2,1.25,2),fur,"head")
		shape(At(0,2.24,-2.06),V(1.75,.57,1.62),bone,"head")
		for _,s in {-1,1} do
			shape(At(s*.85,2.05,-1)*Turn(0,0,s*.34),V(.73,2,.53),fur,"head")
			shape(At(s*.46,2.05,-2.59),V(.16,.63,.16),bone,"head")
		end
		eyes(-2.43,2.79,.6)
	elseif kind=="Spider" then
		shape(At(0,1.58,.78),V(2.7,2.26,3.2),fur)
		shape(At(0,2.58,.9),V(1,.39,1.48),eye)
		shape(At(0,1.24,-1),V(2,1.4,1.91),dark,"head")
		for _,s in {-1,1} do
			for j=1,4 do
				local z=j*.72-1.85
				shape(At(1.53*s,1.56,z)*Turn(0,0,s*.54),V(2.17,.34,.39),fur,"leg",j*s)
				shape(At(2.78*s,1.04,z)*Turn(0,0,s*.37),V(.28,2.37,.34),dark,"leg",j*s)
			end
			shape(At(.39*s,.81,-1.79)*Turn(.31,0,-.35*s),V(.24,.9,.29),bone,"head")
		end
		eyes(-1.91,1.39,.34);eyes(-1.65,1.59,.68)
	elseif kind=="Golem" or kind=="Spirit" then
		shape(At(0,2.44,0),V(2.76,2.37,1.97),fur,nil,nil,true)
		shape(At(0,2.67,-1)*Turn(0,0,.79),V(.81,.81,.25),eye,nil,nil,true)
		shape(At(0,3.99,-.3),V(1.92,1.43,1.62),dark,"head",0,true)
		for _,s in {-1,1} do
			shape(At(s*1.89,3,0)*Turn(0,.3,s*.25),V(1.74,1.67,1.93),fur,"arm",s,true)
			shape(At(s*2,1.92,-.54),V(1.34,1.4,1.52),dark,"arm",s,true)
			shape(At(s*.73,.84,0),V(1.17,1.64,1.3),fur,"leg",s,true)
			shape(At(s*.97,4.73,0)*Turn(0,0,-s*.54),V(.35,1.83,.44),bone,"head",0,true)
			if kind=="Spirit" then
				shape(At(1.83*s,3.93,0),V(2.4,1.18,2.3),0x417755,"arm",s)
				shape(At(1.53*s,5.32,0),V(1.64,.93,1.43),0x659540,"head")
			end
		end
		eyes(-1.15,4,.48)
	else
		local boar=kind=="Boar"
		local mane=if kind=="Beast" then 0xAB535C elseif boar then 0x493028 else 0xC9CCC3
		shape(At(0,1.69,0),V(if boar then 2.5 else 1.85,1.98,3.85),fur)
		shape(At(0,2,-1.04),V(2.19,2.21,1.8),mane)
		shape(At(0,2.21,-1.89),V(1.91,1.71,1.95),fur,"head")
		shape(At(0,1.89,-2.66),V(1.31,.94,1.31),if boar then 0xBB7765 else mane,"head")
		shape(At(0,2,-3.17),V(.77,.47,.35),dark,"head")
		for _,s in {-1,1} do
			shape(At(.68*s,2.99,-1.72)*Turn(.24,0,-.45*s),V(.43,1.1,.54),if boar then dark else fur,"head",0,true)
			if boar or kind=="Beast" then
				shape(At(.81*s,1.99,-2.78)*Turn(-.29,0,-.4*s),V(.31,1.39,.3),bone,"head")
			end
			for _,j in {-1,1} do
				local id=s*j
				shape(At(.66*s,.94,j*1.21),V(.64,1.69,.75),fur,"leg",id)
				shape(At(.66*s,.27,j*1.21-.12),V(.59,.53,.82),dark,"leg",id)
			end
		end
		shape(At(0,2,1.98)*Turn(.91,0,0),if boar then V(.28,.93,.32) else V(.87,2.42,.86),mane,"tail")
		eyes(-2.57,2.43,.6)
	end
	local frames=table.create(#parts)
	local phase=0
	return function(now:number,dt:number)
		local speed=math.min(1,root.AssemblyLinearVelocity.Magnitude/8)
		phase+=dt*(2+speed*10)
		local hit=math.sin(math.pi*math.clamp((now-(model:GetAttribute("StrikeAt") or 0)+.1)/.43,0,1))
		local body=root.CFrame*At(0,-3+size*(.05*math.sin(phase)+speed*.12*math.abs(math.sin(phase))),-hit*.38)
		for i,b in motions do
			local cf=b.base;local id=b.id
			if b.role=="leg" then
				local swing=math.sin(phase+math.abs(id)*1.7)*math.sign(id)*speed
				cf=At(0,math.max(0,swing)*.25*size,swing*.43*size)*cf*Turn(swing*.26,0,0)
			elseif b.role=="head" then cf=At(0,-hit*.25*size,-hit*.52*size)*cf*Turn(-.26*hit,0,0)
			elseif b.role=="arm" then cf=At(0,.26*hit,-hit*1.4)*cf*Turn(hit*1.3,0,0)
			elseif b.role=="tail" then cf=cf*Turn(0,0,math.sin(phase)*.45)
			elseif b.role=="coil" then cf=At(math.sin(phase*.7-id*.7)*size*id*.103,0,0)*cf end
			frames[i]=body*cf
		end
		workspace:BulkMoveTo(parts,frames,Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return skin
