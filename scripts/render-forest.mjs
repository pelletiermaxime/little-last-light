// Original, non-looping forest effects. Run with Node and FFmpeg from the project root.
import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'

const rate = 32000
const tau = 2 * Math.PI
const sin = Math.sin
let samples, seed
function noise() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 2147483648 - 1
}
function range(lo, hi) { return lo + (hi - lo) * (noise() + 1) / 2 }

mkdirSync('audio/forest', { recursive: true })
function render(name, seconds, id, make) {
  seed = id
  samples = new Float32Array(rate * seconds)
  make()
  // Diffuse, quiet returns from the far tree line. Fade the last reflection.
  let peak = 0
  for (let i = 0; i < samples.length; i++) {
    const tap = n => i >= n ? samples[i - n] : 0
    samples[i] += 0.14 * tap(1459) - 0.11 * tap(2441) + 0.075 * tap(4153) + 0.05 * tap(6599)
    samples[i] *= Math.min(1, (samples.length - i - 1) / (rate * 0.16))
    peak = Math.max(peak, Math.abs(samples[i]))
  }
  for (let i = 0; i < samples.length; i++) samples[i] *= 0.73 / peak
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', 'audio/forest/' + name + '.ogg'],
  { input: Buffer.from(samples.buffer) })
}

function layer(at, duration, gain, wave) {
  const start = Math.round(at * rate)
  for (let i = start; i < Math.min(samples.length, start + duration * rate); i++) {
    const t = (i - start) / rate
    samples[i] += gain * wave(t, t / duration)
  }
}

// Two different distances and call shapes. Let the air escape as the call falls.
function hoot(at, duration, hz, gain) {
  let phase = 0, breath = 0, drift = 0
  layer(at, duration, gain, (t, u) => {
    drift += 0.003 * (noise() - drift)
    breath += 0.12 * (noise() - breath)
    const pitch = 0.91 + 0.15 * (1 - Math.exp(-18 * u)) - 0.16 * u ** 2
    phase += tau * hz / rate * (pitch + drift * 0.13 + 0.011 * sin(33 * t))
    const throat = sin(phase) + 0.17 * sin(2 * phase) + 0.046 * sin(3 * phase)
    return sin(Math.PI * u) ** 1.3 * (1 - 0.55 * u) * (throat + 0.33 * breath)
  })
}
render('owl', 3.1, 201, () => {
  hoot(0, 0.59, 393, 1)
  hoot(1.17, 0.21, 377, 0.56)
  hoot(1.42, 0.89, 361, 0.78)
})
render('reply', 2.4, 202, () => {
  hoot(0, 0.28, 484, 0.65)
  hoot(0.44, 1.13, 449, 1)
})

// Irregular trains of opening and closing wings, with a second, farther insect.
render('crickets', 4.8, 203, () => {
  for (const [start, hz, gain] of [[0.03, 3940, 1], [0.72, 4580, 0.29]]) {
    for (let at = start; at < 4.2; at += range(0.39, 0.84)) {
      const n = Math.floor(range(3, 6)), speed = range(0.025, 0.036)
      for (let i = 0; i < n; i++) {
        const f = hz * range(0.985, 1.015)
        layer(at + i * speed, 0.021, gain * range(0.6, 1), (t, u) =>
          sin(Math.PI * u) ** 2 * sin(tau * t * f * (1.03 - 0.035 * u)))
      }
    }
  }
})

function foliage(at, length, gain, color) {
  let low = 0, air = 0, flutter = 0
  layer(at, length, gain, (t, u) => {
    flutter += 0.002 * (noise() - flutter)
    air += color * (noise() - air)
    low += color * 0.26 * (air - low)
    return (air - low) * sin(Math.PI * u) ** 2 * (1 + 7 * flutter)
  })
}
render('leaves', 3.45, 204, () => {
  foliage(0, 2.9, 0.18, 0.41)
  for (const at of [0, 0.54, 1.97]) {
    for (let i = 0; i < 58; i++) {
      foliage(at + range(0, 0.75), range(0.025, 0.27), range(0.06, 0.3), range(0.28, 0.87))
    }
  }
})
render('gust', 5.8, 205, () => {
  foliage(0, 5.65, 1.8, 0.036)
  foliage(0.42, 3.1, 0.35, 0.21)
  foliage(2.49, 2.85, 0.44, 0.16)
  for (let i = 0; i < 90; i++) foliage(range(1, 4.7), range(0.07, 0.63), 0.052, 0.49)
})

// Tiny fractures excite the wood's uneven resonances. The trunk catches,
// slips, then slowly settles. A twig gives way almost immediately.
function fracture(at, f, gain) {
  layer(at, 0.095, gain, (t, u) => {
    const p = tau * t * f
    const wood = sin(p) + 0.52 * sin(2.41 * p) + 0.37 * sin(4.32 * p)
    return Math.min(1, 1800 * t) * Math.exp(-8 * u) * (wood + 1.3 * noise() * Math.exp(-28 * u))
  })
}
render('branch', 2.9, 206, () => {
  for (const [start, duration, strength] of [[0.1, 1.2, 1], [1.61, 0.68, 0.68]]) {
    for (let t = 0; t < duration;) {
      const u = t / duration
      fracture(start + t, range(155, 194) - 42 * u, strength * sin(Math.PI * u) * range(0.3, 1))
      t += (0.011 + 0.046 * u ** 2) * range(0.56, 1.47)
    }
  }
  foliage(0, 2.43, 0.75, 0.12)
})
render('twig', 1.4, 207, () => {
  foliage(0, 0.6, 0.24, 0.4)
  for (const [at, strength] of [[0.22, 0.23], [0.26, 1], [0.273, 0.6], [0.47, 0.27]]) {
    fracture(at, range(543, 1038), strength)
  }
  foliage(0.29, 0.78, 0.19, 0.62)
})
