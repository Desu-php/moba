// Run from the repository root. No Roblox or network connection required.
import {readFileSync, readdirSync} from 'node:fs'
import {sources} from './sync-map.mjs'

const read = file => readFileSync(file,'utf8')
const folder = 'src/client/Locales'
const runtime = read('src/client/Localization.luau')
const tests = read('tests/Localization.spec.luau')
const keys = new Map()
const problems = []
const catalogs = readdirSync(folder).filter(n => n.endsWith('.luau'))
for (const name of [...catalogs.map(n => folder+'/'+n), 'src/client/TechniqueHelp.luau']) {
  const help = name.endsWith('TechniqueHelp.luau')
  const module = name.split('/').pop().replace('.luau','')
  if (!help && (!runtime.includes('"./Locales/' + module + '"')
      || !tests.includes('"../src/client/Locales/' + module + '"'))) {
    problems.push('Missing require for '+name+' in client or tests')
  }
  for (const m of read(name).matchAll(/^\s*\[("(?:\\.|[^"\\])*")\]\s*=\s*("(?:\\.|[^"\\])*")/gm)) {
    const key=JSON.parse(m[1])
    if (help && !/[а-яё]/i.test(key)) continue
    if (keys.has(key)) problems.push('Duplicate '+key+' in '+name+' and '+keys.get(key))
    keys.set(key,name)
    if (!help && JSON.parse(m[2]).split('|').length !== 17) problems.push('Wrong column count for '+key)
  }
}

// Player-facing literals in this project use Russian as the source. Separately
// test composed HUD strings (counters, labels and number formats) in Luau.
const excluded = new Set(['DeveloperCommandService','DeveloperConsoleController','MatchTiming','TechniqueHelp'])
const inactive = new Set(['Великая война шиноби','3 линии  ·  лес  ·  боссы'])
const composite = '%s\n%s · %s  |  %d–%d урона\n%d / %d'
const tokens = /--\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|"((?:\\.|[^"\\\n])*)"|'((?:\\.|[^'\\\n])*)'|\x60((?:\\.|[^\x60\\\n])*)\x60/g
let checked=0
for (const {file,path,source} of sources()) {
  if (file.startsWith(folder+'/') || excluded.has(path.at(-1))) continue
  for (const match of source.matchAll(tokens)) {
    const raw=match[2]??match[3]??match[4]
    if (!raw || !/[а-яё]/i.test(raw)) continue
    const s=raw.replaceAll('\\n','\n').replaceAll('\\"','"')
    if (path.at(-1)==='Battlefields' && inactive.has(s)) continue
    // Native language names stay identical across all 18 UI locales.
    if (path.at(-1)==='LocalizationText' && s==='Русский') continue
    if (path.at(-1)==='TowerService' && s===composite && keys.has(' урона')) continue
    checked++
    if (!keys.has(s)) problems.push(file+':'+source.slice(0,match.index).split('\n').length+'  '+s.slice(0,100))
  }
}
if (problems.length) {
  console.error(problems.join('\n'))
  process.exitCode=1
} else {
  console.log('Localization coverage OK:',checked,'literals,',keys.size,'messages,',catalogs.length,'catalogs')
}
