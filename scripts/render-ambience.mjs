// Run with node scripts/render-ambience.mjs from the project root.
// Render offline so the game only has to play two short, seamless Vorbis loops.
import { spawn } from 'node:child_process'

const rate = 32000
let seed = 17041
function noise() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 2147483648 - 1
}

function render(name, seconds, sample) {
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
  for (let i = 0; i < length; i++) samples[i] *= 0.84 / peak
  const encoder = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', 'audio/' + name + '.ogg'],
    { stdio: ['pipe', 'ignore', 'inherit'] })
  encoder.stdin.end(Buffer.from(samples.buffer))
  encoder.on('close', code => { if (code !== 0) process.exitCode = 1 })
}

// A band of wind through leaves with two slower, overlapping gusts.
let air = 0, rustle = 0, rumble = 0
render('night-wind', 23, t => {
  const gust = 0.56 + 0.26 * Math.sin(0.84 * t) + 0.16 * Math.sin(1.61 * t)
  air += 0.065 * (noise() - air)
  rustle += (0.06 + 0.24 * gust) * (noise() - rustle)
  rumble += 0.015 * (air - rumble)
  return gust * (air - rumble + 0.13 * rustle) + 0.45 * rumble
})

// Low flame flutter, a bed of fine crackles and occasional resonant wood pops.
let flame = 0, crackle = 0, decay = 0, phase = 0, step = 0, hiss = 0
render('wick', 13, t => {
  const flutter = 0.65 + 0.2 * Math.sin(5.7 * t) + 0.15 * Math.sin(13.1 * t)
  flame += 0.027 * (noise() - flame)
  hiss += 0.36 * (noise() - hiss)
  if (noise() > 1 - 28 * flutter / rate) {
    crackle = 0.1 + 0.8 * noise() ** 4
    decay = Math.exp(-(130 + 100 * noise()) / rate)
    step = (1200 + 980 * noise()) * 2 * Math.PI / rate
  }
  crackle *= decay
  phase += step
  return flutter * (flame + 0.07 * hiss) + crackle * (0.55 * Math.sin(phase) + 0.45 * noise())
})
