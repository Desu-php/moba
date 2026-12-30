// Replay pinned code without a checkout. --repo may point at a second clone containing the commits.
import {execFileSync} from 'node:child_process'
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmdirSync, unlinkSync, writeFileSync} from 'node:fs'
import {join, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {parseArgs} from 'node:util'

const {values} = parseArgs({options: {
  repo: {type: 'string'}, luau: {type: 'string'}, legacy: {type: 'boolean'}, candidate: {type: 'string'},
  'previous-v4': {type: 'string'}
}})
const root = fileURLToPath(new URL('../', import.meta.url))
const repo = resolve(values.repo ?? root)
const bundled = join(root, 'build/madara/luau-0.744/luau.exe')
const luau = values.luau ?? process.env.LUAU ?? (existsSync(bundled) ? bundled : 'luau')
if (values.legacy && (values.candidate || values['previous-v4'])) throw Error('Legacy compares the two V3 builds only')
const versions = {
  legacy: '2cac5d360dc161e154befdb423a6ba62a16d1fe5',
  base: values['previous-v4'] ?? 'e907e49b270379c8c76b6f449532a8101eea8bbb',
  quick: values.candidate ?? '87e16874373193e4b7ceaa504458fce2f0b1fefa',
}
const parts = [
  ['shared/Config', 'MatchSizes', 'Battlefields', 'GameModeConfig', 'RoundConfig', 'VillageLobby'],
  ['shared/Game', 'VillageQueue', 'Matchmaking', 'LobbyTicket'],
  ['server/Services', 'RejoinDirectory', 'LobbyTransport', 'VillageParty', 'CrossServerQueue', 'VillageService']
]
const fixture = readFileSync(join(root, 'tests/rounds/RollbackQueuesMock.luau'), 'utf8')
const code = Object.entries(versions).filter(([name]) => values.legacy ? name !== 'quick' : name !== 'legacy')
  .map(([name, ref]) => {
    const revision = execFileSync('git', ['-C', repo, 'rev-parse', '--verify', '--end-of-options', ref+'^{commit}'], {encoding:'utf8'}).trim()
    console.log(name, revision)
    const lines = [`loaders.${name} = function(game, Instance)`, `local shared = game.ReplicatedStorage.Shared`,
      'local script = {Parent = game.modules}',
      'local function require(dep)',
      '  if typeof(dep) ~= "string" then return assert(dep) end',
      '  local key = string.match(dep, "[^/]+$")',
      '  return assert(shared.Config[key] or shared.Game[key], dep)',
      'end']
    for (const [folder, ...names] of parts) {
      const target = folder === 'server/Services' ? 'script.Parent' : 'shared.' + folder.split('/')[1]
      for (const part of names) {
        const file = 'src/' + folder + '/' + part + '.luau'
        const src = execFileSync('git', ['-C', repo, 'show', revision + ':' + file], {encoding:'utf8'})
        lines.push(`${target}.${part} = (function()\n${src}\nend)()`)
      }
    }
    return [...lines, 'end'].join('\n')
  }).join('\n')
mkdirSync(join(root, 'build'), {recursive:true})
const tmp = mkdtempSync(join(root, 'build/rollback-queues-'))
const file = join(tmp, 'rehearsal.luau')
try {
  writeFileSync(file, fixture.replace('-- LOADERS', () => 'local bothV4 = '+Boolean(values['previous-v4'])+'\n'+code))
  execFileSync(luau, [file], {stdio:'inherit', timeout:30000})
} finally {
  if (existsSync(file)) unlinkSync(file)
  rmdirSync(tmp)
}
