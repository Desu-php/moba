import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {MAP, sources, parse, find, sourceOf, sync} from '../../scripts/sync-map.mjs'

test('sync adds folders and replaces sources without touching the scene', () => {
  const xml = '<roblox version="4">\n<Item class="Workspace" referent="W">\n<Properties>\n<string name="Name">Workspace</string>\n</Properties>\n</Item>\n' +
    '<Item class="ReplicatedStorage" referent="R">\n<Properties>\n<string name="Name">ReplicatedStorage</string>\n</Properties>\n</Item>\n</roblox>'
  const file = {path: ['ReplicatedStorage', 'Shared', 'A'], cls: 'ModuleScript', source: 'return "]]>"\n'}
  const out = sync(xml, [file])
  assert.equal(sourceOf(out, find(parse(out), file.path)), file.source)
  assert.equal(find(parse(out), ['ReplicatedStorage', 'Shared']).cls, 'Folder')
  assert.ok(out.startsWith(xml.slice(0, xml.indexOf('<Item class="ReplicatedStorage"'))))
  const again = sync(out, [{...file, source: 'return 2\n'}])
  assert.equal(sourceOf(again, find(parse(again), file.path)), 'return 2\n')
})

test('map sources equal src', () => {
  const xml = readFileSync(MAP, 'utf8')
  const root = parse(xml)
  const stale = sources().filter(f => {
    const item = find(root, f.path)
    return !item || item.cls !== f.cls || sourceOf(xml, item) !== f.source
  })
  assert.deepEqual(stale.map(f => f.file), [])
})
