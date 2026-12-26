import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {unpack} from '../../assets/anim/pack.mjs'
import {EXCLUDED} from '../../scripts/anim-cards.mjs'

// CastMotion keeps one line per hero: \tHero={CastId="Take",...},
function mapped() {
  const text = readFileSync('src/client/Controllers/CastMotion.luau', 'utf8')
  const out = []
  for (const [, hero, body] of text.matchAll(/^\t(\w+)=\{([^{}]*)\},/gm))
    for (const [, id, take] of body.matchAll(/(\w+)="(\w+)"/g)) out.push({hero, id, take})
  return out
}

test('every mapped take exists in its bank', () => {
  for (const {hero, id, take} of mapped()) {
    const bank = unpack(readFileSync(`src/client/Controllers/CastClips/${hero}.luau`, 'utf8'))
    assert.ok(bank.takes.some(t => t.name === take), `${hero}/${id} -> ${take}`)
  }
})

test('no excluded id is mapped', () => {
  for (const {hero, id} of mapped())
    assert.ok(hero !== 'Zabuza' && !EXCLUDED.has(id), `${hero}/${id}`)
})
