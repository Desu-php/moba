import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {unpack, JOINTS} from '../../assets/anim/pack.mjs'

const read = file => readFileSync('src/client/Controllers/'+file+'.luau','utf8')
const takes = Object.fromEntries(unpack(read('CastClips/Neji')).takes.map(t => [t.name,t]))

test('Neji loops close on all joints and foot height, including the return to guard', () => {
  for (const [name, entry] of [['NejiSpin',5],['Neji64',0],['Neji128',0],['NejiGuard',6]]) {
    const {frames,rootY} = takes[name]
    assert.deepEqual(frames[entry],frames.at(-1),name)
    assert.equal(rootY[entry],rootY.at(-1),name)
  }
  for (const i of [6,15]) {
    assert.deepEqual(takes.Neji128.frames[i],takes.NejiGuard.frames[6])
    assert.equal(takes.Neji128.rootY[i],takes.NejiGuard.rootY[6])
  }
  assert.doesNotMatch(read('NejiClips'),/\b(Spin|Stance|Seal|NejiPalm|NejiTwin|Ready)=/)
})

// Evaluate the wrist in the block rig's coordinate system, independent of the renderer.
function wristZ(frame, side) {
  let p = [0,0,0]
  for (const [joint,offset] of [[side+'Elbow',[0,-.75,0]],[side+'Shoulder',[0,-.75,0]],
    ['Waist',[side==='Left'?-1.5:1.5,1.35,0]]]) {
    const [x,y] = frame[JOINTS.indexOf(joint)]
    const [u,v,w] = p.map((a,i) => a+offset[i])
    p = x.map((a,i) => a*u+y[i]*v+w*(x[(i+1)%3]*y[(i+2)%3]-x[(i+2)%3]*y[(i+1)%3]))
  }
  return p[2]
}

test('single and double palm release at frame 12, and both barrages alternate leading hands', () => {
  for (const name of ['NejiPalm','NejiTwin']) {
    const {frames} = takes[name]
    assert.equal(frames.length,15)
    assert.ok(wristZ(frames[12],'Left') < -1.65)
    assert.ok(wristZ(frames[12],'Left') < wristZ(frames[9],'Left') - 1)
    assert.equal(wristZ(frames[12],'Right') < -1.65,name==='NejiTwin')
  }
  for (const [name, step, lead] of [['Neji64',4,'Right'],['Neji128',9,'Left']]) {
    const {frames} = takes[name]
    for(let i=0; i<frames.length; i+=step){
      const right = (i/step%2===0)===(lead==='Right')
      assert.ok(wristZ(frames[i],right?'Right':'Left') < -2, name+' frame '+i)
      assert.ok(wristZ(frames[i],right?'Left':'Right') > -1.15)
    }
  }
})
