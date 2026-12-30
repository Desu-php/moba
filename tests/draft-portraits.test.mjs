import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {inflateSync, zstdDecompressSync} from 'node:zlib'

const source = name => readFileSync(`src/client/Controllers/${name}.luau`, 'utf8')
const atlas = source('DraftPortraitPixels')
const [side, columns, rows, small] = atlas.match(/side = (\d+), columns = (\d+), rows = (\d+), smallSide = (\d+)/).slice(1).map(Number)
const width = columns * side, height = rows * side
const decode = encoded => zstdDecompressSync(Buffer.from(encoded, 'base64'))
const rgba = decode(atlas.match(/data = "([^"]+)"/)[1])

test('every selectable hero has a distinct R15 face in draft order', () => {
  const roster = source('HeroSelectionController').match(/local heroes = \{([\s\S]*?)\n\}/)[1]
  const heroes = [...roster.matchAll(/\{id="(\w+)",name=/g)].map(m => m[1])
  const slots = [...atlas.match(/slots = \{([^}]+)\}/)[1].matchAll(/(\w+)=(\d+)/g)].map(m => [m[1], Number(m[2])])
  assert.equal(heroes.length, columns * rows)
  assert.deepEqual(slots, heroes.map((id, index) => [id, index]))
  assert.equal(new Set(heroes).size, heroes.length)
  assert.equal(rgba.length, width * height * 4)
  const faces = new Set()
  for (const [,index] of slots) {
    const top = Math.floor(index / columns) * side
    const left = index % columns * side
    const face = new Set()
    for (let y = 0; y < side; ++y) for (let x = 0; x < side; ++x) {
      const pixel = rgba.readUInt32LE(((top + y) * width + left + x) * 4)
      assert.equal(pixel >>> 24, 255)
      face.add(pixel)
    }
    assert.ok(face.size > 100)
    faces.add([...face].join(','))
  }
  assert.equal(faces.size, heroes.length)
})

test('the PNG preview and game atlas have identical pixels', () => {
  const png = readFileSync('assets/draft/portraits.png')
  assert.equal(png.readUInt32BE(16), width)
  assert.equal(png.readUInt32BE(20), height)
  const data = []
  for (let p = 8; p < png.length;) {
    const length = png.readUInt32BE(p)
    if (png.toString('ascii', p+4, p+8) === 'IDAT') data.push(png.subarray(p+8,p+8+length))
    p += length + 12
  }
  const scanlines = inflateSync(Buffer.concat(data))
  const stride = width * 4
  for (let y = 0; y < height; ++y) {
    const start = (stride + 1) * y
    assert.equal(scanlines[start], 0)
    assert.ok(scanlines.subarray(start+1, start+1+stride).equals(rgba.subarray(y*stride, (y+1)*stride)))
  }
})

test('fallback samples the same tiles without crossing any hero boundary', () => {
  const pixels = decode(source('DraftPortraitFallback').match(/return "([^"]+)"/)[1])
  const step = side / small
  assert.ok(Number.isInteger(step))
  assert.equal(small % 2, 0)
  assert.ok(small / 2 <= 20)
  assert.equal(pixels.length, columns * rows * small * small * 4)
  for (let k = 0; k < pixels.length; ++k) {
    const x = Math.floor(k/4) % (columns*small), y = Math.floor(k/(4*columns*small))
    let sum = 0
    for (let j = 0; j < step; ++j) for (let i = 0; i < step; ++i)
      sum += rgba[((y*step+j)*width + x*step+i)*4 + k%4]
    assert.equal(pixels[k], Math.round(sum / (step*step)))
  }
})
