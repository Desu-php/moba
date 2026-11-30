--!strict
-- Local coordinates use the combat root as origin. Face details are repeated around the tower.
type Piece = (name: string, color: string, material: string, shape: string,
    x: number, y: number, z: number, width: number, height: number, depth: number,
    face: number, pitch: number, yaw: number, roll: number) -> ()
local function describe(team: string, tier: number, rise: number, piece: Piece)
    local face = 0
    local function block(name: string, color: string, mat: string, x: number, y: number, z: number,
        w: number, h: number, d: number, pitch: number?, roll: number?, shape: string?, yaw: number?)
        piece(name,color,mat,shape or "Block",x,y,z,w,h,d,face,pitch or 0,yaw or 0,roll or 0)
    end
    local function stroke(name: string, color: string, mat: string, x1: number, y1: number,
        x2: number, y2: number, z: number, width: number, depth: number)
        local dx,dy = x2-x1,y2-y1
        block(name,color,mat,(x1+x2)/2,(y1+y2)/2,z,width,math.sqrt(dx*dx+dy*dy),depth,0,-math.deg(math.atan2(dx,dy)))
    end
    local warmStone, timber, lacquer = "828378","553C32","9E4630"
    local ink, iron, crimson = "22202A","484350","A9273B"
    local alliance = team=="Blue"
    local base = if alliance then warmStone else iron
    block("Plinth",base,"Slate",0,-2.55,0,7.7+tier*.23,.9,7.7+tier*.23)
    block("Footing",if alliance then "B1A78E" else ink,"Slate",0,-1.99,0,6.55,.35,6.55)
    if alliance then
        local top = rise+1.35
        block("Watchhouse","E1D2AE","Plaster",0,(top-1.82)/2,0,5.08,top+1.82,5.08)
        block("Gallery",timber,"Wood",0,top+.07,0,6.12,.36,6.12)
        block("LanternChamber","DEC991","Plaster",0,top+1.34,0,3.82,2.3,3.82)
        for side=0,3 do
            face=side*90
            block("CornerPost",timber,"Wood",2.51,(top-1.82)/2,2.51,.39,top+1.85,.39)
            block("GalleryPost",lacquer,"Wood",2.38,top+1.26,2.38,.34,2.58,.34)
            block("Balustrade",lacquer,"Wood",0,top+.64,2.69,5.23,.15,.17)
            for _,x in {-1.6,0,1.6} do
                block("Baluster",timber,"Wood",x,top+.39,2.69,.12,.5,.14)
            end
            for _,x in {-.92,0,.92} do
                block("WindowLattice",timber,"Wood",x,top+1.25,1.95,.105,2.08,.12)
            end
            block("WindowTransom",timber,"Wood",0,top+1.65,1.96,3.82,.14,.12)
            if tier>=2 then
                -- Knee braces below the balcony and a raised masonry footing on the taller keeps.
                for _,sign in {-1,1} do
                    stroke("GalleryBrace",timber,"Wood",sign*1.78,top-.50,sign*2.46,top+.04,2.65,.17,.25)
                end
                block("FoundationCourse","A19883","Slate",0,-.86,2.51,5.1,.60,.28)
                for _,x in {-1.37,1.02} do
                    block("MortarJoint","817866","Slate",x,-.86,2.66,.05,.55,.05)
                end
                if tier==3 then
                    block("LeanToEave","3C626B","Slate",0,.18,2.78,5.71,.19,.88,21)
                    block("LeanToLip",lacquer,"Wood",0,.01,3.17,5.75,.14,.15)
                end
            end
            -- The joint forces' seal, hand-lettered as the blade above the heart in 忍.
            local cy = top-1.46
            block("IndigoStandard","223D5D","Fabric",0,cy,2.62,1.86,2.55,.10)
            block("StandardRod","CAA56B","Metal",0,cy+1.27,2.65,2.16,.13,.17)
            local function brush(x1:number,y1:number,x2:number,y2:number)
                stroke("ShinobiSeal","F7EED6","SmoothPlastic",x1,cy+y1,x2,cy+y2,2.686,.095,.05)
            end
            brush(-.50,.83,.49,.83); brush(.49,.83,.37,.20); brush(.37,.20,.16,.28)
            brush(-.03,.78,-.15,.42); brush(-.15,.42,-.51,.12); brush(-.41,.64,.18,.37)
            brush(-.53,-.28,-.67,-.54); brush(-.30,-.14,-.27,-.58)
            brush(-.27,-.58,.10,-.68); brush(.10,-.68,.42,-.57); brush(.42,-.57,.47,-.38)
            brush(-.02,-.04,.16,-.24); brush(.41,-.12,.61,-.36)
        end
        face=0
        local eave=top+2.63
        -- Four changes of pitch make a concave tile roof with a raised outer lip.
        local section={{0,1.65},{1.0,1.02},{2.25,.36},{3.10,.10},{3.68,.24}}
        for _,side in {0,180} do
            face=side
            for i=1,#section-1 do
                local a,b=section[i],section[i+1]
                local dz,dy=b[1]-a[1],b[2]-a[2]
                local len=math.sqrt(dz*dz+dy*dy)
                local angle=-math.deg(math.atan2(dy,dz))
                local width=7.45+tier*.22
                local z,y=(a[1]+b[1])/2,eave+(a[2]+b[2])/2
                block("GlazedTile",if i%2==0 then "3F7175" else "385F67","Slate",0,y,z,width,.22,len+.045,angle)
                for _,x in {-3,-2,-1,0,1,2,3} do
                    block("TileSeam","537A7A","Slate",x,y+.14,z,.085,.085,len+.04,angle)
                end
            end
            block("EaveFascia",lacquer,"Wood",0,eave+.11,3.65,7.62+tier*.22,.24,.18)
        end
        face=0
        block("CappedRidge","365157","Slate",0,eave+1.78,0,7.65+tier*.22,.34,.40)
        for _,sign in {-1,1} do
            stroke("RidgeHorn","B49661","Metal",sign*3.53,eave+1.78,sign*4.03,eave+2.08,0,.26,.38)
        end
        block("BeaconSocket","BA965D","Metal",0,eave+2.02,0,1.38,.26,1.38)
        for side=0,3 do
            face=side*90
            stroke("BeaconCage","9C7F52","Metal",.48,eave+2.09,.85,eave+2.71,0,.14,.16)
            stroke("BeaconCage","9C7F52","Metal",.85,eave+2.71,.70,eave+3.15,0,.12,.15)
        end
    else
        local shoulder=rise+1.45
        block("CloakBody","312D38","Slate",0,(shoulder-1.83)/2,0,5.16,shoulder+1.83,5.16)
        block("CrownBase",ink,"Slate",0,shoulder+.12,0,5.72,.44,5.72)
        for side=0,3 do
            face=side*90
            block("CornerBinding","514B57","Metal",2.49,(shoulder-1.83)/2,2.49,.40,shoulder+1.85,.40,0,0,"Block",45)
            -- The outer shell and crimson lining share a continuous V-shaped lip.
            local tilt=math.rad(13)
            local low=if side%2==0 then 1.4 else 1.86
            local high=3.20
            local function plate(name:string,color:string,x:number,y:number,inset:number,w:number,h:number,d:number,shape:string?,turn:number?)
                block(name,color,"Slate",x,shoulder+.12+y*math.cos(tilt),2.54+y*math.sin(tilt)+inset,w,h,d,13,0,shape,turn)
            end
            for layer=1,2 do
                local outside=layer==1
                local col=if outside then ink else crimson
                local inset=if outside then 0 else -.165
                local thick=if outside then .24 else .10
                plate("CollarPanel",col,0,low/2,inset,5.50,low,thick)
                for _,sign in {-1,1} do
                    plate("CollarTip",col,sign*1.375,(low+high)/2,inset,thick,high-low,2.75,"Wedge",sign*90)
                end
            end
            for _,sign in {-1,1} do
                local delta=high-low
                local y=(high+low)/2
                block("CrimsonHem","BD484F","Metal",sign*1.375,shoulder+.12+y*math.cos(tilt),2.54+y*math.sin(tilt)-.04,
                    math.sqrt(2.75*2.75+delta*delta)+.03,.14,.34,13,sign*math.deg(math.atan2(delta,2.75)))
            end
            if tier>=2 then
                local claspY=shoulder-2.63
                for _,sign in {-1,1} do
                    stroke("FoldInCloak","413944","Slate",sign*2.40,claspY+.65,sign*.54,claspY-.42,2.59,.18,.13)
                end
                block("CloakClasp","8E7271","Metal",0,claspY-.63,2.65,.37,.37,.16,0,45)
                if tier==3 then
                    block("BasaltBelt","50444D","Slate",0,-.22,2.61,5.14,.30,.30)
                    for _,x in {-1.9,0,1.9} do
                        block("BeltRivet","97605E","Metal",x,-.22,2.80,.17,.17,.12,0,45)
                    end
                end
            end
            local cy=shoulder-1.10
            -- The outline is one plane behind the red lobes, so their overlapping edges disappear.
            for layer=1,2 do
                local outline=layer==1
                local col=if outline then "F4E1CD" else "C93846"
                local z=if outline then 2.64 else 2.74
                local rim=if outline then .16 else 0
                local function lobe(x:number,y:number,w:number,h:number,angle:number)
                    block("CloudCrest",col,"SmoothPlastic",x,cy+y,z,w+rim,h+rim,.12,0,angle,"Ball")
                end
                lobe(-.89,-.08,.98,.61,-5); lobe(-.49,.18,1.02,.94,-12)
                lobe(.08,.41,1.13,1.05,6); lobe(.65,.20,.83,.68,0)
                lobe(.92,-.08,1.21,.40,12); lobe(.22,-.14,1.69,.62,0)
                lobe(1.39,.10,.78,.26,33); lobe(1.68,.31,.39,.17,49)
            end
            local curl={{.60,-.20},{.58,.01},{.42,.20},{.16,.23},{-.01,.10},{.03,-.04},{.16,-.08}}
            for i=1,#curl-1 do
                local a,b=curl[i],curl[i+1]
                stroke("CloudCurl","F4E1CD","SmoothPlastic",a[1],cy+a[2],b[1],cy+b[2],2.82,.085,.055)
            end
        end
        face=0
        block("InnerDais","59434C","Slate",0,shoulder+.52,0,3.05,.55,3.05)
        block("BeaconStem","5B3942","Metal",0,shoulder+1.78,0,1.03,2.31,1.03,0,0,"Block",45)
        block("BeaconSocket","B5484F","Metal",0,shoulder+3.0,0,1.48,.31,1.48,0,0,"Block",45)
    end
    face=0
    for n=1,tier do
        block("RankBand"..n,if alliance then "C3A166" else "9E3C4B","Metal",0,-1.64+(n-1)*.31,0,5.52,.14,5.52)
    end
    -- The beacon stays exposed above the roof or inside the open collar.
    local y=if alliance then rise+7.1 else rise+5.75
    block("Crystal",if alliance then "8BDDED" else "FF606B","Neon",0,y,0,1.52+(tier-1)*.15,1.52+(tier-1)*.15,1.52+(tier-1)*.15,0,if alliance then 0 else 38,if alliance then "Ball" else "Block",35)
end

return table.freeze({describe=describe})

