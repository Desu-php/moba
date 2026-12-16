--!strict
-- IDs pack a 16 bit slot and its generation. Each sample is independently decodable.
local Packet={header=8,stride=11,capacity=80}
function Packet.new(sequence: number, timeMs: number): buffer
 local b=buffer.create(Packet.header+Packet.capacity*Packet.stride)
 buffer.writeu32(b,0,sequence)
 buffer.writeu32(b,4,timeMs%4294967296)
 return b
end
function Packet.newer(seq: number, last: number): boolean
 local d=(seq-last)%4294967296
 return d>0 and d<2147483648
end
@native
local function fixed(n: number): number
 return math.clamp(math.round(n*32),-32768,32767)
end
@native
function Packet.write(b: buffer, index: number, token: number, x: number, y: number, z: number, flags: number)
 local at=8+index*11
 buffer.writeu32(b,at,token)
 buffer.writei16(b,at+4,fixed(x))
 buffer.writei16(b,at+6,fixed(y))
 buffer.writei16(b,at+8,fixed(z))
 buffer.writeu8(b,at+10,flags)
end
function Packet.finish(b: buffer, n: number): buffer
 assert(n>0 and n<=Packet.capacity)
 local copy=buffer.create(Packet.header+n*Packet.stride)
 buffer.copy(copy,0,b,0,buffer.len(copy))
 return copy
end
function Packet.count(b: buffer): number
 local n=(buffer.len(b)-Packet.header)/Packet.stride
 return if n%1==0 and n>=1 and n<=Packet.capacity then n else 0
end
@native
function Packet.read(b: buffer,index: number): (number,number,number,number,number)
 local at=8+index*11
 return buffer.readu32(b,at),buffer.readi16(b,at+4)/32,buffer.readi16(b,at+6)/32,buffer.readi16(b,at+8)/32,buffer.readu8(b,at+10)
end
return table.freeze(Packet)
