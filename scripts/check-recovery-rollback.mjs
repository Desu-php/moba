// Offline V4 rehearsal. Execute the Luau embedded in the two full maps, even
// before the candidate has a commit. Historical 08 expectations stay pinned.
// From the repo root: node scripts/check-recovery-rollback.mjs [path/to/map.rbxlx]
import assert from 'node:assert/strict'
import {execFileSync, spawnSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs'
import {dirname, join, posix, resolve} from 'node:path'
import {MAP, find, parse, sourceOf, sources} from './sync-map.mjs'

const previous = '33fb3fb431a157ed73b362861ea5f723c29fd093'
const bundled = resolve('build/madara/luau-0.744/luau.exe')
const luau = process.env.LUAU || (existsSync(bundled) ? bundled : 'luau')
const read = file => readFileSync(file, 'utf8').replaceAll('\r\n', '\n')
const files = sources()

function image(label, bytes, checkSources) {
  const xml = bytes.toString('utf8')
  const tree = parse(xml)
  const code = new Map()
  for (const file of files) {
    const item = find(tree, file.path)
    if (!checkSources && !item) continue // new modules do not exist in 33fb3fb
    assert.equal(item?.cls, file.cls, label + ' class mismatch: ' + file.file)
    const text = sourceOf(xml, item)
    assert(text != null && (!checkSources || text === file.source), label + ' source mismatch: ' + file.file)
    code.set(file.file, text)
  }
  console.log(label, createHash('sha256').update(bytes).digest('hex'), code.size, 'scripts')
  return path => {
    assert(code.has(path), label + ' missing: ' + path)
    return code.get(path)
  }
}
const base = image(previous, execFileSync('git', ['show', previous + ':' + MAP], {maxBuffer: 96 << 20}), false)
const candidate = image('candidate', readFileSync(process.argv[2] ?? MAP), true)
const root = resolve('build/recovery-rollback')
mkdirSync(root, {recursive:true})
const work = mkdtempSync(join(root, 'run-'))

function run(code, stop = false) {
  const file = join(work, 'rehearsal.luau')
  writeFileSync(file, code + '\n')
  const proc = spawnSync(luau, [file], {encoding:'utf8', timeout:30000})
  if (proc.error) throw proc.error
  const log = proc.stdout + proc.stderr
  if (stop) {
    const record = proc.stdout.match(/^SNAPSHOT (\{.*\})\r?$/m)
    assert(proc.status === 1 && proc.stderr.includes('PLANNED PROCESS STOP') && record, log)
    return record[1]
  }
  assert(proc.status === 0 && !/^BLOCK\b/m.test(proc.stdout), log)
  console.log(proc.stdout.trim())
}

const mock = read('tests/rounds/AccountMock.luau')
function section(from, to) {
  const start = mock.indexOf(from), end = mock.indexOf(to, start + 1)
  assert(start >= 0 && end > start, 'Unknown account fixture: ' + from)
  return mock.slice(start, end)
}
function account(name, get) {
  // Shared virtual storage, independent modules, service state and require caches.
  const seen = new Set()
  function extract(file) {
    if (seen.has(file)) return
    assert(file.startsWith('src/'))
    seen.add(file)
    const source = get(file), path = join(work, name, file)
    mkdirSync(dirname(path), {recursive:true})
    writeFileSync(path, source)
    for (const [,dep] of source.matchAll(/require\(\s*["'](\.[^"']+)["']\s*\)/g))
      extract(posix.join(posix.dirname(file), dep + '.luau'))
  }
  const imports = section('local Shared=', 'local function signal()')
  for (const [,file] of imports.matchAll(/require\("\.\.\/(src\/[^"]+)"\)/g)) extract(file + '.luau')
  const server = section('local function server(db,studio)', 'local folder=')
    .replace(/-- MODULE (\w+)/g, (_, part) => part === 'AccountRecovery' && get === base
      ? 'return nil' : get('src/server/Services/' + part + '.luau'))
  return [
    'local ' + name + ' = (function()',
    imports.replaceAll('../src/', './' + name + '/src/'), server,
    'return {server=server,profile=Profile,prefs=Shared.Game.AccountPreferences,journal=true}',
    'end)()'
  ].join('\n')
}
function profiles() {
  const common = [
    section('local function signal()', 'local function server(db,studio)'),
    account('base', base), account('candidate', candidate),
    section('local folder=', 'do\n\tlocal db=storage()')
  ].join('\n')
  const fixture = read('tests/rounds/RollbackProfile.luau') + '\n' + read('tests/rounds/RecoveryHandoff.luau')
  for (const [from, to] of [['base','candidate'], ['candidate','base']]) {
    console.log('Profile writer', from, '-> reader', to)
    // Reuse 08's new=writer, old=reader convention with both orderings.
    const harness = common + '\nlocal new, old = ' + from + ', ' + to + '\n' + fixture + '\n'
    for (const mode of ['journal','applied','relay']) {
      const record = run(harness + 'capture("' + mode + '")', true)
      run(harness + 'handoff("' + mode + '",' + record + ')')
      if (mode === 'journal') run(harness + 'exercise((' + record + ').data)')
      if (mode === 'relay') run(harness + 'withoutLogin(' + record + ')')
    }
    if (from === 'candidate') {
      const record = run(harness + 'capture("ticket")', true)
      run(harness + 'oldReader(' + record + ')')
    }
  }
}

function queues() {
  const lines = ['local bothV4 = true']
  for (const [name,get] of [['base',base], ['quick',candidate]]) {
    lines.push('loaders.' + name + ' = function(game, Instance)',
      'local shared, script = game.ReplicatedStorage.Shared, {Parent=game.modules}',
      'local function require(dep)',
      '  if typeof(dep) ~= "string" then return assert(dep) end',
      '  local key = string.match(dep, "[^/]+$")',
      '  return assert(shared.Config[key] or shared.Game[key], dep)',
      'end')
    for (const [folder, ...parts] of [
      ['shared/Config','MatchSizes','Battlefields','GameModeConfig','RoundConfig','VillageLobby'],
      ['shared/Game','VillageQueue','Matchmaking','LobbyTicket'],
      ['server/Services','RejoinDirectory','LobbyTransport','VillageParty','CrossServerQueue','VillageService']
    ]) {
      const obj = folder === 'server/Services' ? 'script.Parent' : 'shared.' + folder.split('/')[1]
      for (const part of parts)
        lines.push(obj + '.' + part + '=(function()\n' + get('src/' + folder + '/' + part + '.luau') + '\nend)()')
    }
    lines.push('end')
  }
  const fixture = read('tests/rounds/RollbackQueuesMock.luau')
  assert(fixture.includes('-- LOADERS'))
  run(fixture.replace('-- LOADERS', () => lines.join('\n')))
}

try {
  profiles()
  queues()
  console.log('PASS mixed profile/queue checks. LIMIT lines rule out a direct rollback. Synthetic services only.')
} finally {
  assert.equal(dirname(work), root)
  rmSync(work, {recursive:true, force:true})
}
