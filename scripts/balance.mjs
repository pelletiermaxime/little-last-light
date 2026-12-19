// node scripts/balance.mjs --help
import {execFile} from 'node:child_process';
import {parseArgs, promisify} from 'node:util';
import {mkdir, mkdtemp, readFile, rm, writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const run = promisify(execFile);
const options = Object.fromEntries('nights seeds seed budget elemental light sky plan pulse ember motion layout jobs fps limit out report'.split(' ').map(k=>[k,{type:'string'}]));
const {values: args} = parseArgs({options:{...options,help:{type:'boolean'},watch:{type:'boolean'},compare:{type:'boolean'},checkpoint:{type:'boolean'}}});
if (args.help) {
  console.log(`node scripts/balance.mjs [options]
  --nights 12     nights per independent campaign
  --seed 2500     first night seed, +1 each night
  --seeds 1       campaigns per strategy, +1000 per campaign
  --budget 0      starting energy, excluded from lifetime earnings
  --elemental 20  foreign boss tower advantage in percent (0 disables it)
  --plan all      damage | income | numbers | frost | hybrid2 | hybrid3 | hybrid4
                 single | sparse | light | capped | rush | rushpulse | offense | opening
                 mixed | firstlights | pots | sunspire | cindercoil (two energy levels, one damage, three purchases)
  --ember 100    100 | 80 | all (paired Ember Pot damage percentages, minimum 1)
  --pulse freeze  freeze | brittle | frostbite | switch3 | switch4 | switch5
                 switchN starts on Frostbite, switching to Brittle at damage level N.
                 Use comma-separated plans or effects. "all" keeps the four original
                 plans or the three fixed Pulse effects.
  --motion veteran  veteran | pair (hold + patrol) | hold | patrol | survivor | booster | greedy | experienced | strafe | adaptive | all
                 Use comma-separated motions to compare specific bots.
  --layout rings  rings | fortress | spread | clusters | beginner | all
  --watch         open the interactive Godot spectator window instead of running a batch
  --compare       open four bots on a shared clock. Add --plan all to compare spending, U to see upgrades
  --sky rotate    rotate | neutral | moon | storm | fireflies | meteors | mist | veiled
  --light medium  low | medium | high (greedy, experienced, adaptive and veteran adjust during play)
  --limit 1080    stop an unfinished night after this many simulated seconds
  --fps 30        fixed simulation rate (15, 30 or 60)
  --jobs 4        concurrent Godot processes
  --checkpoint    keep each finished campaign in its own JSON file under the output directory
  --out export/balance   directory for runs.json and index.html
  --report file[,file]   rebuild HTML from saved runs.json files without playing
Use an imported Godot 4.8 project. GODOT_BIN overrides godot.`);
  process.exit(0);
}
function integer(name, fallback, min, max) {
  const value = Number(args[name] ?? fallback);
  if (!Number.isInteger(value) || value < min || value > max) throw Error('Invalid --'+name);
  return value;
}
function choice(name, choices) {
  const index = choices.indexOf(args[name] ?? choices[0]);
  if (index < 0) throw Error('Invalid --'+name);
  return index;
}
function variants(name, list) {
  const index = choice(name, ['all', ...list]);
  return index ? [list[index-1]] : list;
}
const output = resolve(root, args.out ?? 'export/balance');
async function render(reports) {
  const template = await readFile(join(root,'scripts/balance-report.html'),'utf8');
  await mkdir(output,{recursive:true});
  await writeFile(join(output,'index.html'),template.replace('/*BALANCE_DATA*/',()=>JSON.stringify(reports).replaceAll('<','\\u003c')));
}
if (args.report) {
  await render(await Promise.all(args.report.split(',').map(async file=>JSON.parse(await readFile(resolve(root,file),'utf8')))));
  console.log(join(output,'index.html'));
  process.exit(0);
}
const light = args.light ?? 'medium';
const base = {
  nights:integer('nights',12,1,1000), budget:integer('budget',0,0,1000000),
  ...(args.elemental !== undefined && {elemental:integer('elemental',0,0,100)}),
  light:args.light === undefined ? 1 : choice('light',['low','medium','high']),
  sky:choice('sky',['rotate','neutral','moon','storm','fireflies','meteors','mist','veiled'])-2,
  limit:integer('limit',1080,1,3600), fps:integer('fps',30,15,60),
};
if (![15,30,60].includes(base.fps)) throw Error('Use --fps 15, 30 or 60');
const start = integer('seed',2500,0,1e9), repeats = integer('seeds',1,1,1000);
const jobs = integer('jobs',4,1,16);
const configs = [];
const motions = args.motion==='pair' ? ['hold','patrol'] : selection('motion','veteran',['hold','patrol','survivor','booster','greedy','experienced','strafe','adaptive','veteran'],[]);
const layouts = args.layout ? variants('layout',['rings','fortress','spread','clusters','beginner']) : ['rings'];
function selection(name, fallback, standard, extra) {
  const value=args[name] ?? fallback;
  if (value==='all') return standard;
  const items=[...new Set(value.split(','))];
  if (items.some(item=>![...standard,...extra].includes(item))) throw Error('Invalid --'+name);
  return items;
}
const pulsePlans=['frost','hybrid2','hybrid3','hybrid4','single','sparse','light','capped','rushpulse'];
const plans=selection('plan','all',['damage','income','numbers','frost'],[...pulsePlans,'rush','offense','opening','mixed','firstlights','pots','sunspire','cindercoil']);
const emberRates=selection('ember','100',['100','80'],[]).map(Number);
const effects=selection('pulse','freeze',['freeze','brittle','frostbite'],['switch3','switch4','switch5']);
for (let i=0;i<repeats;i++) for (const plan of plans) {
  for (const pulse of pulsePlans.includes(plan) ? effects : [effects[0]]) {
    for (const motion of motions) for (const layout of layouts) for (const ember of emberRates) {
      configs.push({...base,plan,pulse,motion,layout,ember,seed:start+i*1000});
    }
  }
}
const godot = process.env.GODOT_BIN || 'godot';
const version = (await run(godot,['--version'])).stdout.trim();
const revision = (await run('git',['rev-parse','HEAD'],{cwd:root})).stdout.trim();
async function campaign(config) {
  const dir = await mkdtemp(join(tmpdir(),'lll-balance-'));
  try {
    const env = {...process.env, XDG_DATA_HOME:dir, XDG_CONFIG_HOME:dir, XDG_CACHE_HOME:dir, APPDATA:dir};
    const mode = config.watch ? ['--windowed','--resolution','1152x648'] : ['--headless','--disable-render-loop','--fixed-fps',String(base.fps)];
    const {stdout,stderr} = await run(godot,[...mode,
      '--script','tests/simulate_balance.gd','--',JSON.stringify(config)], {
        cwd:root,env,timeout:config.watch ? 0 : 60000+base.nights*120000,maxBuffer:16*1024*1024,
      });
    if (/ERROR:/.test(stderr+stdout)) throw Error((stderr+stdout).slice(0,1500));
    if (config.watch) return;
    const runs = stdout.split('\n').filter(l=>l.startsWith('NIGHT ')).map(l=>JSON.parse(l.slice(6)));
    if (runs.length !== config.nights) throw Error('Incomplete campaign');
    let total = 0;
    for (const [i,r] of runs.entries()) {
      if (r.night !== i+1 || r.seed !== config.seed+i || !(r.seconds>0) || !(r.energy>=0) ||
          Math.abs(r.balance+r.energy-r.banked)>0.001 || r.balance>config.budget+total+0.001)
        throw Error('Inconsistent run '+JSON.stringify(r));
      total += r.energy;
      r.total = total;
    }
    config.elemental = runs[0].elemental;
    return {config,runs};
  } finally {
    await rm(dir,{recursive:true,force:true});
  }
}
if (args.watch || args.compare) {
  await campaign({...configs[0],watch:true,compare:!!args.compare,compare_spending:args.plan==='all',
    motion:motions[0]});
  process.exit(0);
}
const campaigns = [];
let next=0, done=0;
const clock = Date.now();
if (args.checkpoint) await mkdir(output,{recursive:true});
async function worker() {
  while (next<configs.length) {
    const i=next++, c=configs[i];
    const result = await campaign(c);
    campaigns[i]=result;
    if (args.checkpoint) {
      const file = `${c.plan}-${c.pulse}-${c.motion}-${c.layout}-${c.seed}${c.ember === 100 ? '' : '-ember'+c.ember}${args.elemental === undefined ? '' : '-elemental'+c.elemental}.json`;
      await writeFile(join(output,file), JSON.stringify({version,revision,light,elapsed:(Date.now()-clock)/1000,campaigns:[result]}));
    }
    const total = Math.floor(result.runs.at(-1).total);
    const wins = result.runs.filter(r=>r.outcome==='victory').length;
    const strategy=pulsePlans.includes(c.plan) ? c.plan+'/'+c.pulse : c.plan;
    console.log(`[${++done}/${configs.length}] ${strategy} ${c.motion} ${c.layout} seed ${c.seed} · Ember ${c.ember}% · ${total} energy · ${wins} clears`);
  }
}
await Promise.all(Array.from({length:Math.min(jobs, configs.length)},worker));
const report = {version,revision,light,elapsed:(Date.now()-clock)/1000,campaigns};
await mkdir(output,{recursive:true});
await writeFile(join(output,'runs.json'),JSON.stringify(report,null,2)+'\n');
await render([report]);
console.log(`${configs.length*base.nights} nights · ${report.elapsed}s · ${join(output,'index.html')}`);
