import test from 'node:test';
import assert from 'node:assert/strict';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {mkdtemp, readFile, rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';

const runner = fileURLToPath(new URL('../scripts/balance.mjs',import.meta.url));
const run = promisify(execFile);
test('seeded campaigns use real prices and keep starting funds out of lifetime earnings',async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-balance-test-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  async function simulate(...flags) {
    await run(process.execPath,[runner,'--out',out,'--plan','frost','--motion','hold','--nights','2',...flags]);
    const file = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
    return file.campaigns[0].runs;
  }
  const intro = await simulate('--limit','3','--sky','neutral');
  assert.equal(intro[0].outcome,'limit');
  assert.ok(Math.abs(intro[0].energy - 1.2*intro[0].seconds)<0.001);
  assert.equal(intro[1].balance,intro[0].energy);
  const flags=['--budget','60','--seed','42','--limit','35'];
  const runs=await simulate(...flags);
  assert.deepEqual(runs[0].purchases,['pulse tower']);
  assert.equal(runs[0].balance,0);
  assert.equal(runs[0].towers.pulse.count,1);
  assert.ok(runs[0].towers.pulse.hits>0);
  assert.equal(runs[1].total,runs[0].energy+runs[1].energy);
  assert.deepEqual(await simulate(...flags),runs);
  const html=await readFile(join(out,'index.html'),'utf8');
  assert.ok(!html.includes('/*BALANCE_DATA*/'));
  assert.ok(html.includes('Firefly Season'));
});

test('each formation can fill every tower slot using real placement rules', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-layout-test-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  await run(process.execPath,[runner,'--out',out,'--plan','frost','--layout','all','--motion','experienced',
    '--nights','1','--budget','100000','--limit','2']);
  const {campaigns} = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
  assert.deepEqual(campaigns.map(c=>c.config.layout),['rings','fortress','spread','clusters','beginner']);
  for (const c of campaigns) {
    assert.equal(Object.values(c.runs[0].towers).reduce((n,row)=>n+row.count,0),36);
  }
});
