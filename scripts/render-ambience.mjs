// Run with node scripts/render-ambience.mjs from the project root.
// Render offline so the game only has to play two short, seamless Vorbis loops.
import { spawn } from 'node:child_process'

const rate = 32000
let seed = 17041
function noise() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 2147483648 - 1
}

function render(name, seconds, sample, peakLevel = 0.84) {
  if (process.argv.includes('--wick-only') && name !== 'wick') return
  if (process.argv.includes('--wind-only') && name !== 'night-wind') return
  const length = seconds * rate
  const samples = new Float32Array(length)
  let peak = 0
  // Equal-power crossfade the extra second onto the beginning.
  for (let i = 0; i < length + rate; i++) {
    const value = sample(i / rate)
    const j = i % length
    const angle = Math.PI / 2 * Math.min(1, j / rate)
    samples[j] += value * (i < length ? Math.sin(angle) : Math.cos(angle))
    peak = Math.max(peak, Math.abs(samples[j]))
  }
  for (let i = 0; i < length; i++) samples[i] *= peakLevel / peak
  const encoder = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', 'audio/' + name + '.ogg'],
    { stdio: ['pipe', 'ignore', 'inherit'] })
  encoder.stdin.end(Buffer.from(samples.buffer))
  encoder.on('close', code => { if (code !== 0) process.exitCode = 1 })
}

// Drift between irregular targets. Let the color of the air change more
// than its volume. The forest scheduler supplies the occasional passing gust.
function drift(seconds) {
  let start = noise(), end = noise(), phase = 1, step
  return () => {
    if (phase >= 1) {
      start = end
      end = noise()
      phase = 0
      step = 1 / (rate * seconds * (1 + 0.52 * noise()))
    }
    phase += step
    return start + (end - start) * phase * phase * (3 - 2 * phase)
  }
}

// Soft, broad resonances of air moving through branches, driven by noise.
function breeze(damping) {
  let low = 0, band = 0
  return hz => {
    const f = 2 * Math.sin(Math.PI * hz / rate)
    low += f * band
    band += f * (noise() - low - damping * band)
    return band
  }
}

const treetops = breeze(0.46), hollow = breeze(0.19)
const eddy = drift(1.43), draft = drift(0.47), flutter = drift(0.067)
let leaf = 0, dullLeaf = 0
render('night-wind', 23, () => {
  const slow = eddy(), fast = draft()
  const air = treetops(540 + 98 * fast + 65 * slow)
  const boughs = hollow(262 + 39 * slow + 8 * fast)
  leaf += 0.58 * (noise() - leaf)
  dullLeaf += 0.32 * (leaf - dullLeaf)
  const rustle = (leaf - dullLeaf) * (0.12 + 0.07 * flutter() + 0.04 * fast)
  return 0.44 * air + 0.33 * boughs + rustle
}, 0.52)

// Render dense, irregular groups of tiny dry fractures. The game lets only
// short portions through, so each flutter catches a different set of sparks.
seed = 18406
let heat = 0, core = 0, bass = 0, grit = 0, dull = 0
let burst = 0, spark = 0, decay = 0, next = 0
render('wick', 19, () => {
  // Short bursts of low, soft combustion give the sparks some body.
  heat += 0.16 * (noise() - heat)
  core += 0.16 * (heat - core)
  bass += 0.042 * (core - bass)
  if (--next <= 0) {
    burst = 0.7 + 0.3 * noise()
    next = Math.round(rate * (0.078 + 0.052 * noise()))
  }
  burst *= 0.9989

  // Use a fresh grain of filtered noise for each snap. No pitched tails.
  grit += 0.65 * (noise() - grit)
  dull += 0.32 * (grit - dull)
  if (noise() > 1 - (32 + 180 * burst) / rate) {
    spark = 0.55 + 0.38 * noise()
    decay = Math.exp(-1 / (rate * (0.002 + 0.0013 * noise())))
  }
  spark *= decay
  return (core - bass) * (0.055 + 0.94 * burst) + (grit - dull) * spark
}, 0.72)
