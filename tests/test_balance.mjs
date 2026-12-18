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
test('a default batch uses Veteran alone for each plan', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-veteran-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  await run(process.execPath,[runner,'--out',out,'--plan','mixed','--nights','1','--limit','4']);
  const {campaigns} = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
  assert.deepEqual(campaigns.map(c=>c.config.motion),['veteran']);
});

test('matched movement comparisons keep the same opening and forecast', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-strafe-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  const modes=['experienced','strafe','adaptive','veteran'];
  await run(process.execPath,[runner,'--out',out,'--plan','mixed','--motion',modes.join(','),
    '--nights','1','--sky','neutral','--limit','4','--light','medium']);
  const {campaigns} = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
  assert.deepEqual(campaigns.map(c=>c.config.motion),modes);
  const [experienced,medium,adaptive,veteran] = campaigns.map(c=>c.runs[0]);
  for (const r of [medium,adaptive,veteran]) {
    assert.equal(r.seed,experienced.seed);
    assert.equal(r.sky,experienced.sky);
    assert.deepEqual(r.purchases,experienced.purchases);
  }
  assert.ok(Math.abs(adaptive.energy-2*medium.energy)<0.001);
  assert.equal(veteran.energy,adaptive.energy);
});

test('matched Ember openings use the same energy, seed and tower slots', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-ember-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  await run(process.execPath,[runner,'--out',out,'--plan','mixed,firstlights','--motion','experienced',
    '--nights','1','--sky','neutral','--budget','915','--limit','85','--ember','all']);
  const {campaigns} = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
  assert.deepEqual(campaigns.map(c=>c.config.ember),[100,80,100,80]);
  const [base,trial,control,pairedControl] = campaigns.map(c=>c.runs[0]);
  assert.equal(base.balance,0);
  assert.deepEqual(base.purchases,['energy','energy','damage','damage tower','sniper tower','ember tower']);
  assert.deepEqual(base.purchases,trial.purchases);
  assert.equal(base.seed,trial.seed);
  assert.notEqual(base.towers.ember.damage,trial.towers.ember.damage);
  assert.deepEqual(control,pairedControl);
});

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
  const flags=['--budget','60','--seed','44','--limit','35'];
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
    '--nights','1','--budget','100000','--limit','2','--pulse','all']);
  const {campaigns} = JSON.parse(await readFile(join(out,'runs.json'),'utf8'));
  const layouts = ['rings','fortress','spread','clusters','beginner'];
  assert.deepEqual(campaigns.map(c=>c.config.layout),[...layouts,...layouts,...layouts]);
  assert.deepEqual([...new Set(campaigns.map(c=>c.runs[0].pulse))],['Deep Freeze','Brittle','Frostbite']);
  for (const c of campaigns) {
    assert.equal(c.runs[0].levels.energy,10);
    assert.equal(c.runs[0].levels.splash,5);
    assert.equal(Object.values(c.runs[0].towers).reduce((n,row)=>n+row.count,0),36);
  }
});

test('hybrids save for damage before Pulse and switch only at the chosen level', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-hybrid-test-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  const flags = [runner,'--out',out,'--motion','hold','--nights','1','--limit','2','--pulse','switch3'];
  await run(process.execPath,[...flags,'--plan','hybrid2,hybrid3,hybrid4','--budget','1970']);
  const read = async()=>JSON.parse(await readFile(join(out,'runs.json'),'utf8')).campaigns.map(c=>c.runs[0]);
  const [two,three,four] = await read();
  const opening = ['damage tower','ember tower','sniper tower','energy','energy','damage','damage'];
  const pulse = ['pulse tower','slow_rate','slow_strength','slow_duration'];
  assert.deepEqual(two.purchases,[...opening,...pulse]);
  assert.equal(two.balance,0);
  assert.equal(two.pulse,'Frostbite');
  for (const waiting of [three,four]) {
    assert.deepEqual(waiting.purchases,opening);
    assert.equal(waiting.balance,335);
    assert.equal(waiting.pulse,'');
  }
  await run(process.execPath,[...flags,'--plan','hybrid3','--budget','3410','--checkpoint']);
  const [ready] = await read();
  assert.deepEqual(ready.purchases,[...opening,'damage',...pulse]);
  assert.equal(ready.pulse,'Brittle');
  const partial = JSON.parse(await readFile(join(out,'hybrid3-switch3-hold-rings-2500.json'),'utf8'));
  assert.deepEqual(partial.campaigns[0].runs,[ready]);
});

test('specialist limits and damage controls use the intended purchases', async t=>{
  const out = await mkdtemp(join(tmpdir(),'lll-strategies-'));
  t.after(()=>rm(out,{recursive:true,force:true}));
  const plans = 'single,sparse,light,capped,rush,offense,opening,rushpulse';
  const simulate = async (budget,plan=plans)=>{
    await run(process.execPath,[runner,'--out',out,'--motion','hold','--plan',plan,'--pulse','switch3',
      '--budget',String(budget),'--nights','1','--limit','2']);
    return JSON.parse(await readFile(join(out,'runs.json'),'utf8')).campaigns.map(c=>c.runs[0]);
  };
  const [single,sparse,light,capped,rush,offense,opening,rushpulse] = await simulate(100000);
  assert.deepEqual(rushpulse.purchases.slice(0,7),rush.purchases.slice(0,7));
  for (const [r,count] of [[single,1],[sparse,4],[light,8],[capped,2],[rushpulse,4]]) {
    assert.equal(r.towers.pulse.count,count);
    assert.equal(r.pulse,'Brittle');
    for (const key of ['slow_rate','slow_duration','slow_strength']) assert.equal(r.levels[key],r===light?5:1);
  }
  for (const r of [rush,offense,opening]) assert.equal(r.towers.pulse,undefined);
  assert.deepEqual(rush.purchases.slice(3,7),Array(4).fill('energy'));
  assert.deepEqual(opening.purchases.slice(3,7),['energy','energy','damage','damage']);
  assert.equal(offense.levels.health+offense.levels.proximity,0);
  const [mid] = await simulate(10000,'light');
  assert.ok(mid.levels.damage<4);
  assert.equal(mid.levels.slow_duration+mid.levels.slow_strength+mid.levels.slow_rate,3);
});
