// node scripts/balance-pickups.mjs [sets] [jobs] [--markers] [--kinds FLARE,THUNDER] [--seed 47500]
import {execFile} from 'node:child_process';
import {mkdir, mkdtemp, rm, writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {parseArgs,promisify} from 'node:util';

const run = promisify(execFile);
const {values,positionals}=parseArgs({allowPositionals:true,options:{
  markers:{type:'boolean'},kinds:{type:'string'},seed:{type:'string'},fps:{type:'string'}
}});
const sets = Number(positionals[0] ?? 6), jobs = Number(positionals[1] ?? 4);
const start = Number(values.seed ?? 47500), fps = Number(values.fps ?? 30);
const markers = !!values.markers;
const kinds = values.kinds?.split(',') ?? (markers ? ['FIREFLIES','WILDFIRE','BLACK_HOLE'] : undefined);
if (kinds && (new Set(kinds).size!==kinds.length || kinds.some(k=>!k))) throw Error('Expected unique pickup keys');
if (!Number.isSafeInteger(start) || start<0 || ![30,60].includes(fps)) throw Error('Invalid seed or fps');
if (![sets,jobs].every(n=>Number.isInteger(n) && n>0) || jobs>16) throw Error('Expected positive integers and at most 16 jobs');
await mkdir('export/balance',{recursive:true});
const output = await mkdtemp('export/balance/pickups-');
console.log(output);
const queue = [];
for (let i=0; i<sets; i++) {
  for (const [stage, times, budgets] of [
    ['Early',[42,64,82,96,72,88],[915,1800]],
    ['Kiting',[150,210,200,165,220,145],[915,1800]],
    ['Middle',[382,425,442,468,507,530],[7500,10500]],
    ['Late',[797,812,830,844,862,870],[16000,24000]],
    ['Snuffer',[905,908,911,906,909,912],[16000,24000]],
  ]) {
    for (const layout of ['rings','fortress']) for (const budget of budgets)
      queue.push({stage,at:times[i%times.length],motion:'veteran',layout,budget,seed:start+i,
        fps,light:1,plan:budget<2000?'mixed':'hybrid3',warmup:stage==='Kiting'?30:12,
        maxHP:stage==='Snuffer'||stage==='Late',markers,kinds});
  }
}
const results = [];
async function worker() {
  while (queue.length) {
    const config = queue.shift();
    const dir = await mkdtemp(join(tmpdir(),'lll-pickup-'));
    try {
      const env = {...process.env,XDG_DATA_HOME:dir,XDG_CONFIG_HOME:dir,XDG_CACHE_HOME:dir,APPDATA:dir};
      const {stdout,stderr} = await run(process.env.GODOT_BIN || 'godot',
        ['--headless','--disable-render-loop','--fixed-fps',String(config.fps),
          '--script','tests/simulate_pickups.gd','--',JSON.stringify(config)],{env,timeout:150000});
      if (/ERROR:/.test(stderr+stdout)) throw Error(stderr+stdout);
      const record = JSON.parse(stdout.split('\n').find(l=>l.startsWith('PICKUPS ')).slice(8));
      const [control,detour] = record.samples;
      // Kindling changes Veteran's brightness, so its combat can diverge too.
      if (control && (record.samples.length!==(kinds?.length ?? 12)+(markers?2:1) ||
          (markers && record.samples.slice(2).some(s=>s.collected!==detour.collected)) ||
          record.samples.some(s=>s.state!==control.state ||
          s.direct < -0.001 || (!['Black Hole','Sentinel','Wildfire','Fireflies','Flare','Thunderstorm'].includes(s.name) && s.direct>0.001))))
        throw Error('Inconsistent pair '+JSON.stringify(config));
      results.push({config,...record});
      if (results.length%16===0) console.log(results.length,'done');
    } finally {
      await rm(dir,{recursive:true,force:true});
    }
  }
}
await Promise.all(Array.from({length:jobs},worker));
await writeFile(join(output,'runs.json'),JSON.stringify(results));
for (const stage of new Set(results.map(r=>r.config.stage))) {
  const attempts = results.filter(r=>r.config.stage===stage);
  const runs = attempts.filter(r=>r.samples.length);
  console.log(stage,runs.length,'matched controls,',attempts.length-runs.length,'ended before collection');
  const collected = markers ? runs.filter(r=>r.samples[1].collected>=0) : runs;
  if (markers) console.log(collected.length,'collected. Detour vs no marker, reward vs empty marker on collected pairs.');
  for (const [i,s] of (runs[0]?.samples ?? []).entries()) {
    if (i===0) continue;
    const reward = markers && i>1;
    const pairs = reward ? collected : runs;
    if (!pairs.length) continue;
    const mean = fn=> (pairs.reduce((n,r)=>n+fn(r.samples[i],r.samples[reward?1:0]),0)/pairs.length).toFixed(2);
    console.log(s.name,'direct',mean(a=>a.direct),'Δ kills',mean((a,b)=>a.kills-b.kills),
      'Δ HP',mean((a,b)=>a.hp-b.hp),'Δ energy',mean((a,b)=>a.energy-b.energy),'Δ boss',mean((a,b)=>a.boss-b.boss),
      'Δ nearby enemy-seconds',mean((a,b)=>a.pressure-b.pressure),
      'Δ boosted tower-seconds',mean((a,b)=>a.towerSeconds-b.towerSeconds));
    if (s.name==='Stillness' && !markers)
      console.log('  First 5s · Δ kills',mean((a,b)=>a.kills5-b.kills5),
        'Δ seconds boosting',mean((a,b)=>a.boost5-b.boost5),
        'Δ kills after thaw',mean((a,b)=>a.kills-a.kills5-b.kills+b.kills5));
  }
}
