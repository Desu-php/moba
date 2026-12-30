import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync, readdirSync} from 'node:fs'
import {pack, unpack, JOINTS} from '../../assets/anim/pack.mjs'

const rotX = a => [[1, 0, 0], [0, Math.cos(a), Math.sin(a)]]

test('pack then unpack keeps frames', () => {
  const frames = [0, 0.3, -0.7].map(a => JOINTS.map((_, i) => rotX(a + i / 100)))
  const takes = [{name: 'A', frames, rootY: [0, -0.73, 0.1]}, {name: 'B', frames: frames.slice(0, 2), rootY: [0, 0]}]
  const luau = pack({takes})
  assert.match(luau, /A=\{0,2,\{0,-730,100\}\}/)
  assert.match(luau, /B=\{540,1,\{0,0\}\}/) // 3 frames of 180 bytes come first
  const back = unpack(luau).takes
  assert.deepEqual(back.map(t => t.name), ['A', 'B'])
  takes.forEach((take, k) => {
    assert.equal(back[k].frames.length, take.frames.length)
    take.frames.flat(3).forEach((v, i) => assert.ok(Math.abs(v - back[k].frames.flat(3)[i]) < 0.001))
    take.rootY.forEach((v, i) => assert.ok(Math.abs(v - back[k].rootY[i]) < 0.001))
  })
})

// Takes that hand over to another pose instead of the stance: [starts posed, ends posed].
// Neji's palm contact is only 50 ms before control returns. The controller
// blends out the follow-through. Guard and Spin loop after their lead-in.
const CONTINUES = {
  NejiPalm: [false, true], NejiTwin: [false, true], NejiSpin: [false, true],
  NejiGuard: [false, true], Neji64: [true, true], Neji128: [true, true],
  RaikiriCharge: [false, true], RaikiriCarry: [true, true], RaikiriDrive: [true, true],
  RaikiriHold: [true, true], RaikiriStrike: [true, false], KakashiDive: [false, true], KakashiEmerge: [true, false],
  // Naruto: charges end posed, strikes start posed, loops and carries are posed throughout.
  RasenganPrepare: [false, true], OdamaPrepare: [false, true], RasenshurikenPrepare: [false, true], RasenRenPrepare: [false, true],
  RasenganStrike: [true, false], OdamaStrike: [true, false], RasenshurikenStrike: [true, false], RasenshurikenThrow: [true, false],
  KcmRasenganPull: [true, true], KcmRasenganWave: [true, false], RasenganHelper: [true, true], SagePrepare: [true, true],
  Meditation: [true, true], RasenganCarry: [true, true], SageCarry: [true, true], OdamaCarry: [true, true],
  ShurikenCarry: [true, true], RasenRenCarry: [true, true]}

test('shipped banks are neutral at ends', () => {
  const dir = 'src/client/Controllers/CastClips'
  const banks = readdirSync(dir).filter(f => f.endsWith('.luau'))
  assert.ok(banks.length > 0, 'no banks')
  for (const file of banks)
    for (const take of unpack(readFileSync(`${dir}/${file}`, 'utf8')).takes)
      for (const frame of [take.frames[0], take.frames.at(-1)].filter((_, i) => !CONTINUES[take.name]?.[i]))
        frame.forEach(([x, y], i) => {
          const trace = x[0] + y[1] + (x[0] * y[1] - x[1] * y[0])
          const angle = Math.acos(Math.min(1, Math.max(-1, (trace - 1) / 2))) * 180 / Math.PI
          assert.ok(angle < 10, `${file} ${take.name} ${JOINTS[i]} ${angle.toFixed(1)}`)
        })
})

test('Chidori and Raikiri charge once, loop and reach full extension on contact', () => {
  const {takes} = unpack(readFileSync('src/client/Controllers/CastClips/Kakashi.luau', 'utf8'))
  const {RaikiriCharge: charge, RaikiriHold: hold, RaikiriCarry: run, RaikiriDrive: drive, RaikiriStrike: hit} =
    Object.fromEntries(takes.map(t => [t.name, t]))
  assert.equal(charge.frames.length, 1 + .8 * 30)
  assert.ok(charge.rootY[15] < -.3, 'sink into the charge')
  for (const [a, b] of [[charge, hold], [hold, hold], [run, run], [hold, drive], [drive, hit]]) {
    assert.deepEqual(a.frames.at(-1), b.frames[0], a.name + ' to ' + b.name)
    assert.equal(a.rootY.at(-1), b.rootY[0])
  }
  // Right hand in the source take, left hand after reflection for Sasuke.
  const arm = JOINTS.indexOf('RightShoulder')
  const free = JOINTS.indexOf('LeftShoulder')
  assert.ok(charge.frames[15][arm][1][0] > .65 && charge.frames[15][free][1][0] < -.5, 'arms converge')
  for (const frame of run.frames) assert.ok(frame[arm][1][2] < -.4 && frame[free][1][2] > .4, 'trail the loaded arm')
  for (const frame of hit.frames.slice(0, 7)) {
    assert.ok(frame[arm][1][2] > .85, 'no second windup after the hit')
    assert.ok(frame[JOINTS.indexOf('RightElbow')][1][1] > .98)
  }
})

test('looped takes return to their first frame', () => {
  const takes = unpack(readFileSync('src/client/Controllers/CastClips/OrangeNinja.luau', 'utf8')).takes
  for (const name of ['RasenganHelper', 'SagePrepare', 'Meditation', 'RasenganCarry', 'OdamaCarry']) {
    const take = takes.find(t => t.name === name)
    assert.deepEqual(take.frames[0], take.frames.at(-1), name)
  }
})
