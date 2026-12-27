import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {JOINTS, unpack} from '../../assets/anim/pack.mjs'

const {takes} = unpack(readFileSync('src/client/Controllers/CastClips/Sasuke.luau', 'utf8'))
const sample = (take, time, joint) => take.frames[Math.round(time * 30)][JOINTS.indexOf(joint)][1]
const presentation = readFileSync('src/shared/Abilities/SasukePresentation.luau', 'utf8')

test('Nagashi sustains both arms through the four second channel', () => {
  const take = takes.find(t => t.name === 'ChidoriNagashi')
  assert.match(presentation, /ChidoriNagashi=4\b/)
  assert.equal(take.frames.length, 121)
  for (const t of [.2, .85, 1.8, 2.5, 3.6]) {
    assert.ok(sample(take, t, 'LeftShoulder')[0] > .6)
    assert.ok(sample(take, t, 'RightShoulder')[0] < -.6)
  }
})

test('Kirin raises the left arm and strikes on the warning boundary', () => {
  const take = takes.find(t => t.name === 'Kirin')
  assert.match(presentation, /Kirin=2\.5\b/)
  assert.equal(take.frames.length, 76)
  assert.ok(sample(take, 1.3, 'LeftShoulder')[1] < -.9)
  assert.ok(sample(take, 1.3, 'RightShoulder')[1] > .8)
  assert.ok(sample(take, 1.5, 'LeftShoulder')[2] > .95)
  assert.ok(sample(take, 1.6, 'Waist')[2] < -.35)
})

test('planted ankles stay level through both Blender clips', () => {
  for (const take of takes) {
    for (const side of ['Left', 'Right']) {
      take.frames.forEach((frame, i) => {
        const [angle, knee, ankle] = ['Hip', 'Knee', 'Ankle'].map(j => {
          const [, y, z] = frame[JOINTS.indexOf(side + j)][1]
          return Math.atan2(z, y)
        })
        assert.ok(Math.abs(angle + knee + ankle) < .001)
        assert.ok(Math.abs(take.rootY[i] + 1.8 - .9 * (Math.cos(angle) + Math.cos(angle + knee))) < .02)
      })
    }
  }
})
