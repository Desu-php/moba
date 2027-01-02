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
const locales = 'en ru es pt fr de it pl tr id vi th ja ko zh-cn zh-tw ar hi nl'.split(' ')
const localRows = [...page.matchAll(/^\| ([a-z-]+) · ([^|]+) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \|$/gm)]
assert.equal(fields.length,locales.length*5+12)
assert.deepEqual(localRows.map(r=>r[1]),locales)
// Moderation accepted shorter announcements in three locales. Keep the complete launch drafts separate.
const saved = [...page.matchAll(/^### Сохранено · ([a-z-]+) · (\d+)\/1000\n\n```plain\n([\s\S]*?)\n```/gm)]
assert.deepEqual(saved.map(m=>m[1]),['tr','vi','hi'])
const lengths = [889,931,933,921,978,950,956,908,310,869,342,772,410,504,337,337,816,95,979]
assert(page.includes('**Next update** (11/25)'))
const seen = new Set()
for (const [i,code] of locales.entries()) {
  const row = localRows[i]
  const [notice,name,promo,first,body] = fields.slice(5*i,5*i+5)
  assert(page.includes('### Запуск · '+code+' · '+row[2]))
  assert.equal(name,code==='ru' ? 'Война шиноби' : 'War of the Shinobi')
  assert.equal(first,body.split('\n')[0])
  const preview = notice+'\n\n'+body
  assert(notice.trim() && preview.length<=1000 && !notice.includes('\n'))
  assert.deepEqual([name,promo,first,body,preview].map(t=>t.length),row.slice(3).map(Number),code)
  assert(name.length<=50 && promo.length>0 && promo.length<=25 && body.length<=1000)
  assert(!promo.includes('\n') && first && body.split('\n\n').length===7)
  assert.deepEqual(body.match(/\d+/g),['10','8','1','3','30','10','5','8','1','1','5','5'],code+' heroes, needles, bots, level, minutes, drops and teams')
  assert(!/Classic|три линии|instant matchmaking|мгновенн|автозаполн|Robux|guaranteed|auto[- ]?fill|\uFFFD/i.test(promo+'\n'+body))
  const namesByLocale = {
    ru:['Наруто','Саске'],th:['นารูโตะ','ซาสึเกะ'],ja:['ナルト','サスケ'],ko:['나루토','사스케'],
    'zh-cn':['鸣人','佐助'],'zh-tw':['鳴人','佐助'],ar:['ناروتو','ساسكي'],hi:['नारुतो','सासुके']
  }
  for(const hero of namesByLocale[code] ?? ['Naruto','Sasuke']) {
    assert(first.includes(hero),code+' hero '+hero)
    assert.equal(body.split(hero).length,2,code+' repeated hero name')
  }
  const shorter = saved.find(m=>m[1]===code)
  const live = shorter?.[3] ?? preview
  assert.equal(live.length,lengths[i],code+' saved announcement length')
  if (shorter) {
    assert.equal(live.length,Number(shorter[2]))
    assert(live.startsWith(notice+'\n\n'+first.split('?')[0]+'?'),code+' announcement lead')
    assert(live.includes(code==='hi'?'कोनोहा':'Konoha'))
    assert.deepEqual(live.match(/\d+/g),code==='hi'?['10']:['10','30','10','1','1','5','5'])
    assert(!/Classic|Robux|official|#|\uFFFD/i.test(live))
  }
  assert(body.includes('MOBA') && body.includes('PvP'),code)
  assert(!/official|официальн|#|^tags?:/im.test(body),code)
  assert(!seen.has(body),code)
  seen.add(body)
}
console.log('Launch page:',seen.size,'locales. Drafts and saved announcements checked,',saved.length,'shortened.')
const currentEN=fields[4], currentRU=fields[9]
const names = ['Быстрый бой','Арена шиноби','Долина Завершения']
const catalog = ['QuickPlay','Village'].map(f=>read(join(game,'src/client/Locales',f+'.luau'))).join('\n')
for (const key of names) {
  const line = catalog.split('\n').find(l=>l.includes('["'+key+'"]'))
  assert(line,key)
  const parts = line.split('= "')[1].split('"')[0].split('|')
  const translations = [parts[0],key,...parts.slice(1),parts[0]]
  assert.equal(translations.length,locales.length)
  for (const [i,term] of translations.entries()) assert(fields[5*i+4].includes(term),locales[i]+' '+term)
}
assert(currentEN.includes('enemy throne') && currentEN.includes('When Quick battle is available'))
assert(currentRU.includes('вражеский трон') && currentRU.includes('Когда доступен «Быстрый бой»'))
const [ruName,ruPromo,ruFirst,ruBody,enName,enPromo,enFirst,enBody,...alternate] = fields.slice(locales.length*5)
assert.equal(enName,'War of the Shinobi')
assert.equal(ruName,'Война шиноби')
assert.equal(ruFirst,ruBody.split('\n')[0])
assert.equal(enFirst,enBody.split('\n')[0])
for (const s of [currentEN,currentRU]) {
  assert(s.length>0 && s.length<=1000)
  assert(!/Classic|три линии|two heroes|вдвоём/i.test(s))
  assert(page.includes('· '+s.length+'/1000'))
}
for (const [s,terms] of [
  [ruBody,['Быстрый бой','Конохе','без очереди','трёх','каждый сам за себя','убийств за 10 минут','одной линии','трон']],
  [enBody,['Quick battle','Konoha','without waiting','three','free-for-all','kills in 10 minutes','single lane','throne']]
]) for (const term of terms) assert(s.includes(term),term)
const entries = [[ruName,ruPromo,ruBody],[enName,enPromo,enBody],
  [ruName,alternate[0],alternate[1]],[enName,alternate[2],alternate[3]]]
assert.deepEqual(rows.map(m=>m[1]),['A · RU','A · EN','B · RU','B · EN'])
for (const [i,row] of rows.entries()) {
  const [name,promo,body] = entries[i]
  assert(promo && body)
  const lengths = [name,promo,body.split('\n')[0],body].map(t=>t.length)
  assert.deepEqual(lengths,row.slice(2).map(Number))
  assert(lengths[0]<=50 && lengths[1]<=25 && lengths[3]<=1000)
  assert(!/Classic|три линии|только с ПК|Robux|instant matchmaking|автозаполн|мгновенн|guaranteed|auto[- ]?fill/i.test(promo+'\n'+body))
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
assert(read('src/shared/Game/ArenaLoot.luau').includes('Events={300,480}'))
assert(read('src/shared/Game/ArenaRules.luau').includes('Duration=600'))
assert(read('src/shared/Config/MatchSizes.luau').includes('SingleLane = 2, Arena = 4'))
assert(read('src/shared/Abilities/SasukeDefinitions.luau').includes('Восемь электрических игл'))
assert(read('src/server/Services/NarutoSummonService.luau').includes('Domain.takePayload'))
const config=read('src/shared/Config/HeroConfig.luau')
for (const id of ids) assert(new RegExp('\\b'+id+'\\s*=\\s*\\{').test(config),id)
assert(read('src/shared/Config/Battlefields.luau').includes('local classicInLobby = false'))
const sha = data=>createHash('sha256').update(data).digest('hex')
console.log('Sources:',files.length,'Voice IDs:',audio.size,'Draft:',ids.size)
console.log('File SHA-256:',sha(bytes),'LF SHA-256:',sha(xml.replaceAll('\r\n','\n')))
console.log('Local checks only. No publishing, access, moderation or load certification.')
