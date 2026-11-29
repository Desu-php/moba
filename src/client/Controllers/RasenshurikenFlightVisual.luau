--!strict
local Art=require(script.Parent.RasenganVisual)
local Rules=require(game.ReplicatedStorage.Shared.Abilities.RasenshurikenThrowRules)
local Units=require(game.ReplicatedStorage.Shared.Abilities.WorldUnits)
type Flight={paired:boolean,second:Art.Orb?,secondHand:Part?,orb:Art.Orb,model:Model,hand:Part,source:Model?,origin:Vector3,direction:Vector3,at:number,returns:boolean,attachment:Attachment?}
local flights:{[number]:Flight}={}
local V={}
local function remove(id:number)
 local f=flights[id];if f then if f.attachment then f.attachment:Destroy() end;Art.Destroy(f.orb);if f.second then Art.Destroy(f.second) end;f.model:Destroy();flights[id]=nil end
end
function V.Event(message:any,parent:Folder)
 if message.kind=="RasenshurikenFlightEnd" or message.kind=="RasenshurikenDetonate" then remove(message.id);return end
 if message.kind~="RasenshurikenFlight" then return end
 local count=0;for _ in flights do count+=1 end;if count>=32 then return end
 local m=Instance.new("Model");m.Name="ThrownRasenshuriken";m:SetAttribute("RasenganVariant","Rasenshuriken");m:SetAttribute("RasenganPhase","Holding");m:SetAttribute("RasenganStartedAt",message.releaseAt)
 local hand=Instance.new("Part");hand.Name="HumanoidRootPart";hand.Anchored=true;hand.CanCollide=false;hand.CanTouch=false;hand.CanQuery=false;hand.Transparency=1;hand.Parent=m;m.Parent=parent
 local attachment:Attachment?=nil
 local source=message.source :: Model;local palm=source:FindFirstChild("RightHand")
 if message.returns and palm and palm:IsA("BasePart") then
  attachment=Instance.new("Attachment");attachment.Name="KcmRasenshurikenTether";attachment.Parent=palm
  local tip=Instance.new("Attachment");tip.Parent=hand
  local beam=Instance.new("Beam");beam.Name="ChakraTether";beam.Attachment0=attachment;beam.Attachment1=tip;beam.FaceCamera=true
  beam.Color=ColorSequence.new(Color3.fromRGB(255,191,53),Color3.fromRGB(255,237,149));beam.Width0=.24;beam.Width1=.12;beam.LightEmission=.75;beam.Transparency=NumberSequence.new(.16);beam.Segments=8;beam.Parent=hand
 end
 local second:Art.Orb?=nil;local secondHand:Part?=nil
 if message.paired then second=Art.Create(parent,m,true);secondHand=hand:Clone();secondHand.Parent=m end
 local flight:Flight={paired=message.paired==true,second=second,secondHand=secondHand,orb=Art.Create(parent,m,true),model=m,hand=hand,source=source,origin=message.position :: Vector3,direction=message.direction :: Vector3,at=message.releaseAt :: number,returns=message.returns==true,attachment=attachment}
 flights[message.id]=flight
end
function V.Update(now:number,dt:number)
 for id,f in flights do
  local elapsed=math.max(0,now-f.at)
  if elapsed>(if f.returns then 2.3 else 1.3) or not f.source or not f.source.Parent then remove(id);continue end
  local ticks=if elapsed<1 then math.min(33,elapsed/.03) else 33+math.min(33,(elapsed-1)/.03)
  local offset=if f.paired then 101+45*math.min(33,ticks) else Rules.offset(ticks,f.returns)
  local side=Vector3.new(-f.direction.Z,0,f.direction.X)*Units.toStuds(50)
  local pos=f.origin+f.direction*Units.toStuds(offset)+Vector3.new(0,1.5,0)+(if f.paired then side else Vector3.zero)
  if f.second and f.secondHand then
   f.secondHand.CFrame=CFrame.lookAt(pos-side*2,pos-side*2+f.direction)*CFrame.new(0,1,.25)
   Art.Update(f.second,f.model,f.secondHand,now,dt)
  end
  f.hand.CFrame=CFrame.lookAt(pos,pos+f.direction)*CFrame.new(0,1,.25)
  local hand=f.source:FindFirstChild("RightHand")
  Art.Update(f.orb,f.model,if now<f.at and hand and hand:IsA("BasePart") then hand else f.hand,now,dt)
 end
end
function V.Clear() for id in flights do remove(id) end end
return V
