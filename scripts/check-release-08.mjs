// Read-only checks. Optional argument is the root of a clean game export, not a new map.
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {existsSync, readFileSync, readdirSync} from 'node:fs'
import {dirname, join, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {MAP, parse, sources, find, sourceOf} from './sync-map.mjs'

const root = fileURLToPath(new URL('../', import.meta.url))
const game = resolve(process.argv[2] ?? root)
const docs = join(root, 'docs/release')
const media = join(docs,'08-STORE-MEDIA')
const read = path => readFileSync(path,'utf8').replaceAll('\r\n','\n')
const page = read(join(docs,'08-ROBLOX-PAGE.md'))
const fields = [...page.matchAll(/```text\n([\s\S]*?)\n```/g)].map(m=>m[1])
const rows = [...page.matchAll(/^\| ([AB] · (?:RU|EN)) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \|$/gm)]
assert.equal(fields.length,9)
assert.equal(fields[0],'War of the Shinobi')
assert.deepEqual(rows.map(m=>m[1]),['A · RU','A · EN','B · RU','B · EN'])
for (const [i,row] of rows.entries()) {
  const promo = fields[1+i*2], body = fields[2+i*2]
  const lengths = [fields[0],promo,body.split('\n')[0],body].map(t=>t.length)
  assert.deepEqual(lengths,row.slice(2).map(Number))
  assert(lengths[0]<=50 && lengths[1]<=25 && lengths[3]<=1000)
  assert(!/Classic|три линии|только с ПК|Robux|instant matchmaking/i.test(body))
  console.log(row[1], lengths.join(' / '))
}

const paths = ['08-ROBLOX-PAGE.md','08-RELEASE-CANDIDATE.md','08-ROLLBACK.md','08-STORE-MEDIA/README.md']
const urls = new Set()
for (const relative of paths) {
  const path = join(docs,relative)
  for (const [,href] of read(path).matchAll(/\]\(([^)\s]+)\)/g)) {
    if (href.startsWith('https://')) {
      urls.add(new URL(href).href)
    } else {
      assert(existsSync(resolve(dirname(path),href.split('#')[0])), relative+' links to '+href)
    }
  }
}
console.log('Local links resolved. HTTPS URL syntax checked:',urls.size)
const boards = readdirSync(media).filter(f=>f.endsWith('.svg'))
const shapes = boards.map(f=>{
  const svg=read(join(media,f))
  const tag=svg.match(/<svg\b[^>]*>/)?.[0] ?? ''
  const w=Number(tag.match(/\bwidth="(\d+)(?:px)?"/)?.[1])
  const h=Number(tag.match(/\bheight="(\d+)(?:px)?"/)?.[1])
  assert(tag.includes('viewBox="0 0 '+w+' '+h+'"'),f)
  assert(!/<(?:script|image|foreignObject)\b/i.test(svg),f)
  return w+'x'+h
})
console.log('Planning diagrams:',shapes)
assert(shapes.includes('512x512') && shapes.filter(s=>s==='1920x1080').length>=2)

process.chdir(game)
const bytes = readFileSync(MAP)
const xml = bytes.toString('utf8')
const tree = parse(xml)
const files = sources()
const audio = new Set()
for (const file of files) {
  const item = find(tree,file.path)
  assert(item && item.cls===file.cls && sourceOf(xml,item)===file.source,file.file)
  const name = file.path.at(-1)
  if (['HeroVoice','NagatoAudio'].includes(name)) {
    const data = xml.slice(item.start,item.end).match(/<BinaryString name="AttributesSerialize"><!\[CDATA\[([\s\S]*?)\]\]>/)
    assert(data,name)
    const serialized = Buffer.from(data[1],'base64')
    const meta = JSON.parse(read(file.file.replace(/\.luau$/,'.meta.json'))).attributes
    for (const [key,value] of Object.entries(meta)) {
      if (typeof value!=='string' || !value.startsWith('rbxassetid://')) continue
      // Check that the named attribute and URI occur together in the full place.
      const typeAndSize = Buffer.alloc(5)
      typeAndSize[0] = 2
      typeAndSize.writeUInt32LE(Buffer.byteLength(value),1)
      const pattern = Buffer.concat([Buffer.from(key),typeAndSize,Buffer.from(value)])
      assert(serialized.includes(pattern),name+' '+key)
      audio.add(value)
    }
  } else if (['ItachiVoice','ZabuzaVoice'].includes(name)) {
    audio.add(file.source.match(/rbxassetid:\/\/\d+/)[0])
  }
}
assert.equal(audio.size,92,'Recheck Permissions > Assets against changed voice inventory')
assert(xml.includes('<int name="MaxPlayersInternal">30</int>'))
const draft = read('src/client/Controllers/HeroSelectionController.luau').split('local heroes = {')[1].split('\n}')[0]
const ids = new Set([...draft.matchAll(/\bid\s*=\s*"(\w+)"/g)].map(m=>m[1]))
assert.equal(ids.size,10)
const config=read('src/shared/Config/HeroConfig.luau')
for (const id of ids) assert(new RegExp('\\b'+id+'\\s*=\\s*\\{').test(config),id)
assert(read('src/shared/Config/Battlefields.luau').includes('local classicInLobby = false'))
const sha = data=>createHash('sha256').update(data).digest('hex')
console.log('Sources:',files.length,'Voice IDs:',audio.size,'Draft:',ids.size)
console.log('File SHA-256:',sha(bytes),'LF SHA-256:',sha(xml.replaceAll('\r\n','\n')))
console.log('Local checks only. No publishing, access, moderation or load certification.')
