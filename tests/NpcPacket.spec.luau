--!strict
local P=require("../src/shared/Combat/NpcPacket")
local b=P.new(4294967295,4294967299)
assert(P.newer(0,4294967295) and not P.newer(5,5) and not P.newer(41,42))
assert(buffer.readu32(b,4)==3)
for i=0,P.capacity-1 do P.write(b,i,65536+i,i/7,-i/11,i/9,i%3) end
local payload=P.finish(b,P.capacity)
assert(buffer.len(payload)==888 and P.count(payload)==80)
for i=0,P.count(payload)-1 do
 local key,x,y,z,flags=P.read(payload,i)
 assert(key==65536+i and flags==i%3)
 assert(math.abs(x-i/7)<=1/64 and math.abs(y+i/11)<=1/64 and math.abs(z-i/9)<=1/64)
end
assert(P.count(buffer.create(0))==0 and P.count(buffer.create(18))==0)
-- Ten receivers, independent loss, reorder, reuse and periodic absolute repair.
for peer=1,10 do
 local last=0
 for seq=1,1200 do
  if seq%10==peer%10 and seq~=1200 then continue end
  local nextSeq=if seq%13==0 then seq-2 else seq
  local snap=P.new(nextSeq,seq*80)
  P.write(snap,0,65537,seq/16,-3,0,1)
  local id,x=P.read(snap,0)
  if id==65537 and P.newer(nextSeq,last) then
   assert(x==seq/16)
   last=nextSeq
  end
 end
 assert(last==1200)
end
print("PASS NPC packet quantization, bounds, sequence wrap, reorder and loss")
