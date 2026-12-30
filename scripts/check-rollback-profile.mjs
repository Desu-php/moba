// Run from the repository root. Both trees are read with git show, never checked out.
// node scripts/check-rollback-profile.mjs [older] [candidate] [source repository] [--retain-preferences]
import {execFileSync, spawnSync} from 'node:child_process'
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs'
import {dirname, join, posix, resolve} from 'node:path'
import assert from 'node:assert/strict'

const args=process.argv.slice(2)
const retainPreferences=args.at(-1)==='--retain-preferences'
if (retainPreferences) args.pop()
const [oldRef='a8f97f5', newRef='87e1687', repo='.'] = args
const git = (...args) => execFileSync('git', ['-C',repo,...args], {encoding:'utf8'}).replaceAll('\r\n','\n')
const rev = ref => git('rev-parse','--verify','--end-of-options',ref+'^{commit}').trim()
const older = rev(oldRef), candidate = rev(newRef)
const show = (sha,path) => git('show',sha+':'+path)
const exe = resolve('build/madara/luau-0.744/luau.exe')
const luau = process.env.LUAU || (existsSync(exe) ? exe : 'luau')
console.log('Profile rehearsal:',older,'->',candidate)
if (retainPreferences) console.log('SIMULATION ONLY: older worker with candidate AccountPreferences')
mkdirSync('build',{recursive:true})
const work = mkdtempSync(resolve('build/rollback-profile-'))

// Reuse only the virtual clock, fake services, server scaffold and sample board.
// The service, storage adapter and all required domain modules come from each tree.
const mock = show(rev('e907e49'),'tests/rounds/AccountMock.luau')
const section = (from,to) => {
  const i=mock.indexOf(from), j=mock.indexOf(to,i+1)
  assert(i>=0 && j>i,'Missing mock boundary '+from)
  return mock.slice(i,j)
}
function server(name,sha) {
  const seen = new Set()
  function extract(path) {
    if (seen.has(path)) return
    assert(path.startsWith('src/'))
    seen.add(path)
    const keep = retainPreferences && name==='old' && path==='src/shared/Game/AccountPreferences.luau'
    const source = show(keep ? candidate : sha,path)
    const file = join(work,name,path)
    mkdirSync(dirname(file),{recursive:true})
    writeFileSync(file,source)
    for (const match of source.matchAll(/require\(\s*["'](\.[^"']+)["']\s*\)/g)) {
      extract(posix.join(posix.dirname(path),match[1]+'.luau'))
    }
  }
  const imports = section('local Shared=', 'local function require(v)')
  for (const match of imports.matchAll(/require\("\.\.\/(src\/[^"]+)"\)/g)) extract(match[1]+'.luau')
  const adapter = 'src/server/Services/AccountStore.luau'
  const hasStore = !!git('ls-tree',sha,'--',adapter).trim()
  const scaffold = section('local function server(db,studio)','local folder=')
    .replace('UserId=17,Parent=players,','UserId=17,Parent=players,GetJoinData=function() return {} end,')
    .replace('-- MODULE AccountStore',() => hasStore ? show(sha,adapter) : 'return nil')
    .replace('-- MODULE AccountService',() => show(sha,'src/server/Services/AccountService.luau'))
  return [
    'local '+name+'=(function()',
    imports.replaceAll('../src/','./'+name+'/src/'),
    'local function require(v) return assert(v) end',scaffold,
    'return {server=server,profile=Profile,prefs=Shared.Game.AccountPreferences,journal='+hasStore+'}',
    'end)()'
  ].join('\n')
}

try {
  const harness=[
    section('local function signal()', 'local function server(db,studio)'),
    server('old',older),server('new',candidate),
    section('local folder=', 'do\n\tlocal db=storage()'),
    readFileSync('tests/rounds/RollbackProfile.luau','utf8')
  ].join('\n')
  const file=join(work,'test.luau')
  function run(code,stop=false) {
    writeFileSync(file,harness+'\n'+code+'\n')
    const proc=spawnSync(luau,[file],{encoding:'utf8',timeout:30000})
    if (proc.error) throw proc.error
    if (!stop && proc.status===0) return console.log(proc.stdout.trim())
    if (stop && proc.status===1 && proc.stderr.includes('PLANNED PROCESS STOP')) {
      const snapshot=proc.stdout.match(/^SNAPSHOT (\{.*\})\r?$/m)
      assert(snapshot,'No persistent record at interruption')
      return snapshot[1]
    }
    throw Error('Unexpected Luau termination '+proc.status+'\n'+proc.stdout+'\n'+proc.stderr)
  }
  // An uncaught exception aborts each child with its worker still suspended.
  // Only that child's synthetic database value is supplied to the next process.
  const pending=run('interrupt(false)',true)
  const applied=run('interrupt(true)',true)
  run('recover('+pending+',false)')
  run('recover('+applied+',true)')
  run('exercise('+pending+')')
  // The immediately preceding V4 server understands the schema but loses
  // a hanging first write on close. Run this regression only on pinned inputs.
  if (candidate === '87e16874373193e4b7ceaa504458fce2f0b1fefa' && !retainPreferences &&
      ['a8f97f546659cacc613823ad70eecdb896f019af','fe3d25174f19192314e6ddfd49d0a1e189613085'].includes(older)) {
    run('stalledShutdown()')
  }
} finally {
  rmSync(work,{recursive:true,force:true})
}
