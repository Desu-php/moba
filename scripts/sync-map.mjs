// Copy the Luau sources in src/ into the full Studio map. Only script sources
// (and missing script/folder instances) change; the authored scene is untouched.
// node scripts/sync-map.mjs [--out build/copy.rbxlx]
import {readFileSync, writeFileSync, readdirSync, mkdirSync} from 'node:fs'
import {pathToFileURL} from 'node:url'
import {randomBytes} from 'node:crypto'
import {dirname} from 'node:path'

export const MAP = 'releases/Naruto-Legend.rbxlx'
const ROOTS = [['src/shared', ['ReplicatedStorage', 'Shared']], ['src/server', ['ServerScriptService', 'Server']],
  ['src/client', ['StarterPlayer', 'StarterPlayerScripts', 'Client']]]
const lf = text => text.replaceAll('\r\n', '\n')

// Rojo's naming rules for .luau and .lua files.
export function sources() {
  const out = []
  const walk = (dir, path) => {
    for (const entry of readdirSync(dir, {withFileTypes: true})) {
      if (entry.isDirectory()) walk(`${dir}/${entry.name}`, [...path, entry.name])
      const m = entry.isFile() && entry.name.match(/^(.+?)(\.server|\.client)?\.luau?$/)
      if (!m) continue
      const cls = m[2] === '.server' ? 'Script' : m[2] === '.client' ? 'LocalScript' : 'ModuleScript'
      out.push({file: `${dir}/${entry.name}`, path: m[1] === 'init' ? path : [...path, m[1]], cls,
        source: lf(readFileSync(`${dir}/${entry.name}`, 'utf8'))})
    }
  }
  for (const [dir, path] of ROOTS) walk(dir, path)
  return out
}

export function parse(xml) {
  const root = {children: [], end: xml.lastIndexOf('</roblox>')}
  const stack = [root]
  for (const m of xml.matchAll(/<!\[CDATA\[[\s\S]*?\]\]>|<Item\b([^>]*)>|<\/Item>/g)) {
    if (m[1]) {
      const item = {cls: m[1].match(/class="(\w+)"/)[1], start: m.index + m[0].length, children: []}
      stack.at(-1).children.push(item)
      stack.push(item)
    } else if (m[0] === '</Item>') stack.pop().end = m.index
  }
  const name = item => {
    const own = xml.slice(item.start, item.children.length ? item.children[0].start : item.end)
    item.name = own.match(/<string name="Name">([^<]*)<\/string>/)?.[1]
    item.children.forEach(name)
  }
  root.children.forEach(name)
  return root
}

export const find = (root, path) => path.reduce((item, part) => item?.children.find(c => c.name === part), root)

// Studio-saved items use ProtectedString; some imported ones use a plain string.
const SOURCE = /<(ProtectedString|string) name="Source">((?:<!\[CDATA\[[\s\S]*?\]\]>|[^<])*)<\/\1>/
const decode = body => body.replace(/<!\[CDATA\[([\s\S]*?)\]\]>|&(lt|gt|quot|apos|amp);/g,
  (_, cdata, entity) => cdata ?? {lt: '<', gt: '>', quot: '"', apos: "'", amp: '&'}[entity])
const cdata = text => `<![CDATA[${text.replaceAll(']]>', ']]]]><![CDATA[>')}]]>`

export function sourceOf(xml, item) {
  const own = xml.slice(item.start, item.children.length ? item.children[0].start : item.end)
  const m = own.match(SOURCE)
  return m && lf(decode(m[2]))
}

function element(cls, name, source, children = '') {
  const code = source === undefined ? '' : `<ProtectedString name="Source">${cdata(source)}</ProtectedString>\n`
  return `<Item class="${cls}" referent="RBX${randomBytes(16).toString('hex').toUpperCase()}">\n<Properties>\n` +
    `<string name="Name">${name}</string>\n${code}</Properties>\n${children}</Item>\n`
}

export function sync(xml, files) {
  // One edit per pass keeps every offset valid; the map holds a few hundred scripts.
  for (const file of files) {
    const root = parse(xml)
    const item = find(root, file.path)
    if (item) {
      if (sourceOf(xml, item) === file.source) continue
      const end = item.children.length ? item.children[0].start : item.end
      const own = xml.slice(item.start, end).replace(SOURCE, () => `<ProtectedString name="Source">${cdata(file.source)}</ProtectedString>`)
      xml = xml.slice(0, item.start) + own + xml.slice(end)
      continue
    }
    let depth = file.path.length - 1
    while (depth > 0 && !find(root, file.path.slice(0, depth))) depth--
    const parent = find(root, file.path.slice(0, depth))
    let block = element(file.cls, file.path.at(-1), file.source)
    for (let i = file.path.length - 2; i >= depth; i--) block = element('Folder', file.path[i], undefined, block)
    xml = xml.slice(0, parent.end) + block + xml.slice(parent.end)
  }
  return xml
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const out = process.argv.includes('--out') ? process.argv[process.argv.indexOf('--out') + 1] : MAP
  const before = readFileSync(MAP, 'utf8')
  const after = sync(before, sources())
  mkdirSync(dirname(out), {recursive: true})
  writeFileSync(out, after)
  console.log(after === before ? 'map already matches src' : `wrote ${out}`)
}
