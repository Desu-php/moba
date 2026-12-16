--!strict
-- Use the same CLI with and without --codegen. This measures the codec, not transport.
local P=require("../src/shared/Combat/NpcPacket")
local samples={}
for run=1,6 do
 local checksum=0
 local start=os.clock()
 for seq=1,10000 do
  local b=P.new(seq,seq*83)
  for i=0,79 do P.write(b,i,i+65536,i/16,-i/8,seq%64,1) end
  local packet=P.finish(b,80)
  for i=0,79 do
   local id,x,y,z,f=P.read(packet,i)
   checksum+=id+x+y+z+f
  end
 end
 local ms=(os.clock()-start)*1000
 if run>1 then table.insert(samples,ms) end
 print(run,ms,checksum)
end
table.sort(samples)
print("median ms", samples[3])
