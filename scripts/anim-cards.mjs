// Ability cards. Source of truth: docs/animations/abilities.json
// Run from the repository root: node scripts/anim-cards.mjs
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs'
import {pathToFileURL} from 'node:url'

export const LIST = 'docs/animations/abilities.json'
// Fire and black flame. Every Zabuza ability is excluded by hero.
export const EXCLUDED = new Set(('SasukeFireball PhoenixFlowers KirinPrepare KirinBoost Kirin Amaterasu AmaterasuWall ' +
  'AmaterasuChidori Enton EntonMagatama EntonPull Extinguish ItachiFire ItachiPhoenix ItachiJump ItachiBlackFire ' +
  'ItachiFlame ItachiExtinguish ObitoFire ObitoBarrier ObitoGuardSelf DragonFlames GreatFireLine GreatFireFront AshConceal').split(' '))

const SOURCES = {
  Kakashi: [['KakashiDefinitions', /add\(\d,\d,"(\w+)","([^"]+)"/g]],
  Nagato: [['NagatoDefinitions', /(?:add\("|\{id=")(\w+)",(?: minRank=\d+,)?(?: name=)? ?"([^"]+)"/g]],
  Sasuke: [['SasukeDefinitions', /^spell\("(\w+)","([^"]+)"/gm]],
  Obito: [['ObitoDefinitions', /add\("(\w+)","([^"]+)"/g]],
  Madara: [['MadaraDefinitions', /add\("(\w+)","([^"]+)"/g]],
  Guy: [['GuyDefinitions', /add\("(\w+)","([^"]+)"/g]],
  Neji: [['NejiDefinitions', /add\("(\w+)","([^"]+)"/g]],
  Zabuza: [['ZabuzaDefinitions', /add\("(\w+)","([^"]+)"/g]],
  Itachi: [['ItachiDefinitions', /ids=\{([^}]+)\}/g]],
  OrangeNinja: [['NarutoExtraCatalog', /^ (\w+)=\{name="([^"]+)"/gm]],
}

export function definedIds() {
  const out = []
  for (const [hero, sources] of Object.entries(SOURCES))
    for (const [file, pattern] of sources) {
      const text = readFileSync(`src/shared/Abilities/${file}.luau`, 'utf8')
      for (const m of text.matchAll(pattern))
        if (hero === 'Itachi') for (const id of m[1].match(/Itachi\w+/g) ?? []) out.push({hero, id, name: id})
        else out.push({hero, id: m[1], name: m[2]})
    }
  return out
}

export const load = () => JSON.parse(readFileSync(LIST, 'utf8'))

const PARTS = [['prepare', 'Подготовка'], ['release', 'Выпуск'], ['hold', 'Удержание'], ['recover', 'Возврат']]

function card(a, list) {
  const shared = a.take ? list.filter(b => b !== a && b.take === a.take).map(b => `${b.hero}/${b.id}`) : []
  const rows = [
    ['Клавиша или книга', a.slot], ['Поза сейчас', a.poseSource], ['Эффект сейчас', a.fxSource],
    ['Новый клип', a.take], ['Длительность, с', a.duration], ['Момент выпуска, с', a.release],
    ['Стихия эффекта', a.element], ['Слои эффекта', a.layers], ['Клип также у', shared.join(', ')],
    ['Анимация', a.anim], ['Эффект', a.fx],
  ]
  const motion = PARTS.map(([key, title]) => `- **${title}.** ${a.motion?.[key] ?? 'заполняется при переделке'}`)
  return [`# ${a.name} (${a.hero} · \`${a.id}\`)`, '', '| | |', '| --- | --- |',
    ...rows.map(([k, v]) => `| ${k} | ${v || '—'} |`), '', '## Движение', '', ...motion, '',
    ...(a.images ?? []).flatMap(i => [`![${a.name}](${i})`, '']),
  ].join('\n')
}

export function render(list) {
  const out = new Map(list.map(a => [`docs/animations/${a.hero}/${a.id}.md`, card(a, list)]))
  const index = ['# Карточки способностей', '', 'Генерируются из `abilities.json` командой `node scripts/anim-cards.mjs`.', '',
    '| Герой | Способность | Анимация | Эффект |', '| --- | --- | --- | --- |',
    ...list.map(a => `| ${a.hero} | [${a.name}](${a.hero}/${a.id}.md) | ${a.anim} | ${a.fx} |`), ''].join('\n')
  return out.set('docs/animations/README.md', index)
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  for (const [path, text] of render(load())) {
    mkdirSync(path.slice(0, path.lastIndexOf('/')), {recursive: true})
    writeFileSync(path, text)
  }
}
