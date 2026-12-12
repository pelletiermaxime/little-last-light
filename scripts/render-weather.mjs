// node scripts/render-weather.mjs from the project root. No runtime synthesis.
import { spawn } from 'node:child_process'

const rate = 32000
const tau = 2 * Math.PI
let seed = 203
function random() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 4294967296
}
const noise = () => 2 * random() - 1

function encode(name, samples, channels) {
  let peak = 0
  for (const s of samples) peak = Math.max(peak, Math.abs(s))
  for (let i = 0; i < samples.length; i++) samples[i] *= 0.86 / peak
  const encoder = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', String(channels), '-i', '-', '-c:a', 'libvorbis', '-q:a', '4',
    'audio/forest/' + name + '.ogg'], { stdio: ['pipe', 'ignore', 'inherit'] })
  encoder.stdin.end(Buffer.from(samples.buffer))
  encoder.on('close', code => { if (code !== 0) process.exitCode = 1 })
}

// Damped resonances of a leaf or a low rumble, excited by filtered noise.
function band(hz, damping) {
  let low = 0, mid = 0
  const f = 2 * Math.sin(Math.PI * hz / rate)
  return () => {
    low += f * mid
    mid += f * (noise() - low - damping * mid)
    return mid
  }
}

// Wrap every individual impact around the loop boundary. Wide, diffuse rain
// underneath, with softer pattering on foliage at different depths.
const length = rate * 14
const rain = new Float32Array(length * 2)
for (let i = 0; i < 14000; i++) {
  const start = Math.floor(random() * length)
  const pan = random() * tau / 4
  const flutter = band(550 + 4200 * random(), 0.28 + random() * 0.6)
  const gain = 0.035 + 0.26 * random() ** 6
  const decay = rate * (0.003 + 0.025 * random())
  for (let j = 0; j < 6 * decay; j++) {
    const sample = flutter() * gain * Math.exp(-j / decay) * Math.min(1, j / 24)
    const k = ((start + j) % length) * 2
    rain[k] += sample * Math.cos(pan)
    rain[k + 1] += sample * Math.sin(pan)
  }
}
for (let channel = 0; channel < 2; channel++) {
  const bed = [band(420, 0.9), band(1100, 0.85), band(3200, 0.8)]
  for (let i = 0; i < length + rate; i++) {
    const fade = Math.min(1, i / rate) * tau / 4
    rain[2 * (i % length) + channel] += (0.85 * bed[0]() + 0.52 * bed[1]() + 0.22 * bed[2]())
      * (i < length ? Math.sin(fade) : Math.cos(fade))
  }
}
encode('rainfall', rain, 2)

const drip = new Float32Array(rate * 0.36)
const slap = band(1800, 0.42)
for (let i = 0; i < drip.length; i++) {
  const t = i / rate
  drip[i] = Math.min(1, t * 1200) * (slap() * Math.exp(-t * 110) +
    Math.sin(tau * (560 * t + 1600 * t * t)) * Math.exp(-t * 52) * 0.52 +
    Math.sin(tau * 290 * t) * Math.exp(-t * 36) * 0.32)
}
encode('drip', drip, 1)

// Overlapping fronts arrive from different directions. Keep the bass
// centered, with early reflections traveling from the left to the right.
const thunder = new Float32Array(rate * 6 * 2)
for (const [start, gain, hz, decay, pan] of [
  [0, 0.5, 156, 0.21, -0.52], [0.12, 0.92, 80, 0.63, -0.28],
  [0.33, 0.9, 52, 1.12, 0], [0.66, 0.55, 118, 0.46, 0.42],
  [1.05, 0.62, 72, 0.8, 0.31], [1.56, 0.48, 47, 1.25, 0],
  [2.41, 0.28, 86, 0.56, -0.32], [3.08, 0.32, 60, 0.78, 0.12],
]) {
  const roll = band(hz, 0.5)
  const echo = band(hz * 2.25, 0.7)
  for (let i = Math.round(start * rate); i < thunder.length / 2; i++) {
    const t = i / rate - start
    const fade = Math.min(1, (6 - i / rate) * 2)
    const value = (roll() + echo() * 0.27) * gain * (1 - Math.exp(-35 * t)) * Math.exp(-t / decay) * fade
    thunder[2 * i] += value * (1 - pan)
    thunder[2 * i + 1] += value * (1 + pan)
  }
}
encode('thunder', thunder, 2)
