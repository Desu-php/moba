--!strict
local S=require(script.Parent.NagatoSculpt)
local Art={}
local cached:Folder?=nil
local rgb=Color3.fromRGB
local v=Vector3.new
local ink,robe,trim=rgb(38,28,46),rgb(60,46,65),rgb(128,99,135)
local flesh,shadow,light=rgb(148,119,113),rgb(87,66,77),rgb(177,143,128)
local gold,ivory=rgb(185,147,80),rgb(215,200,171)
function Art.template():Folder
	if cached then return cached end
	local s=S.surface()
	local oval,tube,tri=S.oval,S.tube,S.tri
	tube(s,{{0,.09,.24,2.72,1.89},{0,1.49,.34,3.42,2.12},{0,2.92,.52,3.09,1.96},{0,3.92,.38,2.03,1.53}},robe,16)
	tube(s,{{0,2.47,-.15,1.12,1.09},{0,3.92,-.16,1.76,1.36},{0,5.31,.04,2.28,1.63},{0,6.72,.12,2.19,1.62},{0,7.19,.24,1.81,1.39}},flesh,16)
	for _,d in {-1,1} do
		local a,b,c,e=v(d*.94,1.98,-1.41),v(d*3.44,4.76,-.45),v(d*2.82,4.87,.95),v(d*1.62,2.52,1.50)
		tri(s,a,b,c,ink);tri(s,a,c,e,robe)
		tube(s,{{a.X,a.Y,a.Z,.10},{b.X,b.Y,b.Z,.12},{c.X,c.Y,c.Z,.09}},trim)
		oval(s,d*1.84,5.34,-.32,.67,1.44,.63,shadow,0,d*.24)
		oval(s,d*1.36,5.24,-1.34,1.16,1.26,.59,light,d*.27)
		oval(s,d*.92,6.02,-1.49,1.45,.88,.39,shadow,d*.15)
		S.eye(s,CFrame.new(d*.90,6.04,-1.7)*CFrame.Angles(0,-d*.12,d*.13),1.08,ink,rgb(187,165,201))
		tube(s,{{d*.21,6.37,-1.71,.20},{d*.77,6.55,-1.78,.22},{d*1.50,6.61,-1.39,.14},{d*1.83,6.44,-1.06,.046}},ink)
		for j=0,2 do tube(s,{{d*.67,5.65-j*.18,-1.62,.046},{d*1.21,5.49-j*.16,-1.59,.057},{d*1.72,5.54-j*.15,-1.17,.024}},shadow,6) end
		tube(s,{{d*1.77,7.13,-.72,.15},{d*2.04,6.16,-.87,.13},{d*2.02,5.24,-.84,.12},{d*1.93,4.61,-1.08,.14}},gold)
	end
	tube(s,{{0,6.38,-1.52,.30,.23},{0,5.71,-1.72,.31,.26},{0,5.30,-1.91,.50,.32}},shadow)
	oval(s,0,5.33,-1.98,.88,.49,.44,light)
	oval(s,0,4.51,-1.59,3.08,1.71,.57,shadow);oval(s,0,4.46,-1.88,2.67,1.46,.26,ink)
	for j=-3,3 do local x=j*.32
		tube(s,{{x,5.04,-2.05,.13},{x,4.84,-2.08,.105},{x,4.68,-2.08,.024}},ivory,7)
		tube(s,{{x,3.92,-2.0,.13},{x,4.08,-2.06,.105},{x,4.23,-2.07,.023}},ivory,7)
	end
	tube(s,{{0,6.82,.1,2.10,1.52},{0,7.00,.1,2.64,1.89},{0,7.30,.12,2.60,1.89},{0,7.42,.12,2.23,1.62}},ink,16)
	tube(s,{{0,7.22,.10,2.12,1.55},{0,7.73,.17,2.17,1.52},{0,8.18,.31,1.96,1.38},{0,8.35,.4,1.55,1.09}},robe,14)
	for _,d in {-1,1} do
		tube(s,{{d*.74,7.53,-1.38,.065},{d*1.57,7.54,-1.02,.065},{d*2.07,7.47,-.28,.05}},gold)
	end
	local folder=Instance.new("Folder");S.bake(s,folder);cached=folder;return folder
end
return Art
