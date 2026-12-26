// Run: node --test "tests/anim/*.test.mjs"
import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync, existsSync} from 'node:fs'
import {load, render, EXCLUDED, definedIds} from '../../scripts/anim-cards.mjs'

const list = load()

test('every ability has a unique hero/id card', () => {
  const keys = list.map(a => `${a.hero}/${a.id}`)
  assert.equal(new Set(keys).size, keys.length)
  for (const {hero, id} of definedIds())
    assert.ok(keys.includes(`${hero}/${id}`), `no card for ${hero}/${id}`)
})

test('excluded ids stay excluded', () => {
  for (const a of list) {
    const out = a.hero === 'Zabuza' || EXCLUDED.has(a.id)
    assert.equal(a.anim === 'не трогаем', out, `${a.hero}/${a.id} anim`)
    assert.equal(a.fx === 'не трогаем', out, `${a.hero}/${a.id} fx`)
  }
})

test('generated cards match the list', () => {
  for (const [path, text] of render(list)) {
    assert.ok(existsSync(path), `missing ${path}`)
    assert.equal(readFileSync(path, 'utf8').replaceAll('\r\n', '\n'), text, path)
  }
})
