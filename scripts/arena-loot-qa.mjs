// Studio only. Generate an isolated solo place with two known artifacts and accelerated events.
import { readFileSync,writeFileSync,mkdirSync } from "node:fs"
import { MAP,sync,sources } from "./sync-map.mjs"
let xml=sync(readFileSync(MAP,"utf8"),sources())
for (const [a,b] of [
 ["Roster.connectedCount(members)<2","Roster.connectedCount(members)<1"],
 ["eligible<2 and current.phase","eligible<1 and current.phase"],
 ["First=15, Interval=30","First=2, Interval=5"],
 ["Events={300,480}","Events={15,29}"],
 ["pool[rng:NextInteger(1,#pool)],pos,now,true",'if now-started<5 then "Mirror" else "JoninVest",pos,now,true'],
 ["Duration=600, Final=60","Duration=44, Final=6"],
]) {
 if(xml.split(a).length!==2) throw Error(a)
 xml=xml.replace(a,b)
}
const duel=process.argv.includes("--duel")
xml=sync(xml,duel?[{path:["ServerScriptService","DuelQA"],cls:"Script",source:readFileSync("tests/ArenaLootDuel.server.luau","utf8")}]:["server","client"].map((side,i)=>({
 path:i?["StarterPlayer","StarterPlayerScripts","ArtifactQA"]:["ServerScriptService","ArtifactQA"],
 cls:i?"LocalScript":"Script",source:readFileSync("tests/ArenaLoot."+side+".luau","utf8")
})))
mkdirSync("build/arena",{recursive:true})
writeFileSync(duel?"build/arena/ArtifactsDuel.rbxlx":"build/arena/ArtifactsQA.rbxlx",xml)
