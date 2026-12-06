--!strict
-- First time two moving spheres touch during their common flight interval.
-- The caller supplies squared speed, position·velocity and squared separation minus radius².
return function(speedSquared: number, radialSpeed: number, separation: number, duration: number): number?
 if duration<0 then return nil end
 if separation<=0 then return 0 end
 if speedSquared<=0 or radialSpeed>=0 then return nil end
 local discriminant=radialSpeed*radialSpeed-speedSquared*separation
 if discriminant<0 then return nil end
 local time=separation/(-radialSpeed+math.sqrt(discriminant))
 return if time<=duration then time else nil
end
