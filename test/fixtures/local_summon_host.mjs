import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readFileSync, mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {bindLocalSummonPreview} from '../../integrations/summon-local/read-only.mjs';
const source = resolve(process.argv[2]);
const mode = process.argv[3] ?? 'matrix';
assert.equal(execFileSync('git',['-C',source,'rev-parse','HEAD'],{encoding:'utf8'}).trim(),
  '6e41a79b425377ea491a14cce145865409cb386a');
async function load(path) { return import(pathToFileURL(join(source,path))); }
const {HostIdentity} = await load('microkernel/src/identity.js');
const {SnapshotStore} = await load('microkernel/src/store.js');
const {InteractionSession} = await load('runtime/src/interaction-session.js');
const {compileInteractionProgram} = await load('runtime/src/interaction-program.js');
const fixture = JSON.parse(readFileSync('test/fixtures/summon_preview_v1.json', 'utf8'));
function run(caseName) {
  const dir = mkdtempSync(join(tmpdir(),'geochat-host-fixture-'));
  const store = new SnapshotStore(join(dir,'core.db'));
  const geo = new HostIdentity(), sourceAuth = new HostIdentity();
  const gh = geo.authenticate(fixture.owner), sh = sourceAuth.authenticate(fixture.owner);
  const foreign = sourceAuth.authenticate('other-owner');
  let now = 100, epoch = 1, geoScene = 'geotalk', revision = 1;
  const context = () => ({creatureId: 'companion', sceneRevision: revision});
  const actual = new InteractionSession(store,sourceAuth,{currentContext:context,clock:()=>now,ttlMs:1000});
  const read = actual.read.bind(actual);
  try {
    actual.create(sh,'create-contrast',{sessionId:fixture.session,context:context(),
      program:compileInteractionProgram(fixture.program.declaration),
      source:{kind:'host-declaration',referenceId:'test-only',modelId:null}});
    const host = bindLocalSummonPreview({
      resolveGeo: (g) => ({owner:geo.resolve(g),scene:geoScene,epoch}),
      resolveSummon: sourceAuth.resolve.bind(sourceAuth), now:()=>now,
      readSummon: (s,r) => {
        const output=read(s,r);
        if(caseName==='during-read') geo.revoke(fixture.owner);
        return output;
      },
    });
    const issue = (g=gh,s=sh,n=1) => host.issue({geoHandle:g,summonHandle:s,session:fixture.session,generation:n});
    if(caseName==='foreign') return assert.throws(()=>issue(gh,foreign));
    if(caseName==='forged') return assert.throws(()=>issue({},sh));
    const grant=issue();
    if(caseName==='geo-revoke') geo.revoke(fixture.owner);
    if(caseName==='summon-revoke') sourceAuth.revoke(fixture.owner);
    if(caseName==='geo-aba') { geoScene='other'; epoch++; geoScene='geotalk'; epoch++; }
    if(caseName==='source-scene') revision++;
    if(caseName==='expiry') now=1100;
    if(caseName==='clock-rollback') now=99;
    if(caseName==='replaced') issue(gh,sh,2);
    if(caseName==='host-revoke') host.revoke();
    if(caseName==='populated') actual.edit(sh,'synthetic-edit',{sessionId:fixture.session,expectedRevision:1,changes:{title:'Private value must never cross'}});
    if(caseName==='closed') actual.close(sh,'synthetic-close',{sessionId:fixture.session,expectedRevision:1});
    if(caseName==='live') {
      const payload=grant.read();
      assert.deepEqual(JSON.parse(payload),fixture);
      assert.throws(()=>grant.read());
      assert.throws(()=>issue());
      assert.equal(actual.read(sh,{sessionId:fixture.session}).saveCount,0);
      return payload;
    }
    assert.throws(()=>grant.read(),/preview_unavailable/);
  } finally { store.close(); rmSync(dir,{recursive:true,force:true}); }
}
if (mode==='live') console.log(run('live'));
else if (mode==='revoked') { run('geo-revoke'); process.exitCode=42; }
else {
  for (const name of ['live','foreign','forged','geo-revoke','summon-revoke','geo-aba','source-scene',
    'expiry','clock-rollback','replaced','host-revoke','populated','closed','during-read']) {
    run(name); console.log(name+': passed');
  }
}
