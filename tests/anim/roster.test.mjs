import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync, existsSync} from 'node:fs'
import {JOINTS, unpack} from '../../assets/anim/pack.mjs'
import {load} from '../../scripts/anim-cards.mjs'

const read = name => readFileSync('src/client/Controllers/'+name+'.luau','utf8')
const banks = {}
for (const hero of ['Guy','Nagato','Madara','Sasuke','Obito','Common','Itachi','Kakashi']) {
  banks[hero] = Object.fromEntries(unpack(read('CastClips/'+hero)).takes.map(t=>[t.name,t]))
}
function angle(take,frame,key) {
  const [,y,z] = take.frames[frame][JOINTS.indexOf(key)][1]
  return Math.atan2(z,y)*180/Math.PI
}

test('every roster sheet references a shipped take and a three-view preview',()=>{
  for(const a of load().filter(a=>a.poseSource?.startsWith('CastMotion → '))){
    const bank=a.poseSource.split(' → ')[1]
    assert.ok(banks[bank]?.[a.take],a.id)
    for (const path of a.images) assert.ok(existsSync('docs/animations/'+a.hero+'/'+path),path)
  }
  const motion=read('CastMotion')
  for(const [,bank,id] of motion.matchAll(/=\{"(\w+)","(\w+)"\}/g)){
    assert.ok(banks[bank]?.[id],bank+'/'+id)
  }
  assert.doesNotMatch(read('ObitoClips'),/Cast\w+=/)
  assert.doesNotMatch(read('ItachiClips'),/(Gold|Slam|Seal)=/)
})

test('Guy extends his kick on contact, alternates 14 punches and drives the fifth Sekizo',()=>{
  const g=banks.Guy
  assert.ok(angle(g.GuySenpu,13,'RightHip')>100 && Math.abs(angle(g.GuySenpu,13,'RightKnee'))<12)
  assert.ok(g.GuyNight.rootY[56]<-.9 && g.GuyNight.rootY[72]>.5)
  assert.ok(angle(g.GuyNight,72,'RightKnee')>-10)
  for(let i=1;i<=14;i++) {
    assert.equal(angle(g.GuyAsa,i*3,'RightShoulder')>angle(g.GuyAsa,i*3,'LeftShoulder'),i%2===0)
  }
  assert.ok(angle(g.GuyLeft,7,'LeftShoulder')>100)
  assert.ok(angle(g.GuySekizo,7,'RightShoulder')>100)
  assert.ok(angle(g.GuyFinish,7,'Waist')<angle(g.GuySekizo,7,'Waist'))
})

test('planted casts keep both feet on the support plane between keys',()=>{
  for(const hero of ['Common','Itachi','Madara','Nagato','Obito','Sasuke']){
    for(const t of Object.values(banks[hero])){
      if(t.name==='Summon')continue
      for(const side of ['Left','Right'])t.frames.forEach((frame,i)=>{
        const [hip,knee,ankle]=['Hip','Knee','Ankle'].map(key=>angle(t,i,side+key)*Math.PI/180)
        assert.ok(Math.abs(hip+knee+ankle)<.001,t.name)
        assert.ok(Math.abs(t.rootY[i]+1.8-.9*(Math.cos(hip)+Math.cos(hip+knee)))<.02,t.name+' '+i)
      })
    }
  }
})

test('gravity, lightning and the fan reach the correct release poses',()=>{
  const n=banks.Nagato
  assert.ok(angle(n.ShinraTensei,14,'RightElbow')<10)
  assert.ok(angle(n.BanshoTenin,15,'RightElbow')>90)
  assert.ok(angle(banks.Sasuke.ChidoriEiso,23,'LeftElbow')<8)
  assert.ok(angle(banks.Madara.GunbaiGuard,24,'RightShoulder')>52)
  assert.ok(angle(banks.Madara.GunbaiGuard,24,'RightElbow')>34)
  const summon=banks.Common.Summon
  assert.equal(summon.rootY[18],-.86)
  assert.equal(summon.rootY[19],summon.rootY[18])
  assert.ok(Math.abs(angle(summon,18,'RightElbow')-32)<.01)
})
