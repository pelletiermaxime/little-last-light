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
  if (process.argv.includes('--morning-only') && name !== 'morning') return
  if (process.argv.includes('--moonlight-only') && name !== 'moonlight') return
  seed = id
  samples = new Float32Array(rate * seconds)
  const channels = make() ?? [samples]
  // Diffuse, quiet returns from the far tree line. Fade the last reflection.
  let peak = 0
  const out = new Float32Array(samples.length * channels.length)
  for (const [channel, data] of channels.entries()) {
    for (let i = 0; i < data.length; i++) {
      const tap = n => i >= n ? data[i - n] : 0
      data[i] += 0.14 * tap(1459) - 0.11 * tap(2441) + 0.075 * tap(4153) + 0.05 * tap(6599)
      data[i] *= Math.min(1, (data.length - i - 1) / (rate * 0.16))
      peak = Math.max(peak, Math.abs(data[i]))
      out[i * channels.length + channel] = data[i]
    }
  }
  for (let i = 0; i < out.length; i++) out[i] *= 0.73 / peak
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', String(channels.length), '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', 'audio/forest/' + name + '.ogg'],
  { input: Buffer.from(out.buffer) })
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

// A soft glass resonance blooms out of the Drencher's collapse. Keep
// the body centered and let the upper partials drift apart in stereo.
render('moonlight', 5.5, 209, () => {
  const stereo = [samples, new Float32Array(samples.length)]
  for (const [i, channel] of stereo.entries()) {
    samples = channel
    const side = i * 2 - 1
    foliage(0.36, 4.6, 0.53, 0.11)
    for (const [hz, gain, delay] of [[293.66, 1, 0], [588, 0.41, 0.12], [881, 0.24, 0.32], [1472, 0.10, 0.49]]) {
      const f = hz + (hz > 500 ? side * 0.22 : 0)
      layer(0.65 + delay, 4.32, gain, (t, u) =>
        sin(tau * f * t) * (1 - Math.exp(-2.7 * t)) * (1 - u) ** 2.8)
    }
  }
  return stereo
})

// Dawn is a single stereo scene. Leave room for the collapse and first
// notes, then let a higher call answer from the opposite side of the path.
render('morning', 12, 208, () => {
  const left = samples, right = new Float32Array(samples.length)
  for (const side of [left, right]) {
    samples = side
    foliage(1.25, 10.5, 0.44, 0.075)
    foliage(2.7, 6.2, 0.12, 0.36)
  }
  function chirp(at, duration, start, end, arc, gain, pan) {
    let phase = 0, drift = 0
    const offset = Math.round(at * rate)
    for (let i = 0; i < duration * rate; i++) {
      const u = i / (duration * rate)
      drift += 0.025 * (noise() - drift)
      const hz = start + (end - start) * u + arc * 4 * u * (1 - u) + 95 * drift
      phase += tau * hz / rate
      const voice = sin(phase) + 0.094 * sin(2 * phase) + 0.017 * noise()
      const value = gain * sin(Math.PI * u) ** 1.45 * voice
      left[offset + i] += value * Math.sqrt(1 - pan)
      right[offset + i] += value * Math.sqrt(1 + pan)
    }
  }
  for (const [at, pan, gain] of [[2.64, -0.53, 0.66], [7.83, -0.38, 0.49]]) {
    chirp(at, 0.21, 1740, 2340, 175, gain, pan)
    chirp(at + 0.26, 0.12, 2080, 1620, 310, gain * 0.76, pan)
    chirp(at + 0.48, 0.27, 2280, 1540, -210, gain * 0.84, pan)
  }
  for (const [at, pan, gain] of [[4.13, 0.61, 0.46], [6.37, 0.18, 0.19], [9.6, 0.48, 0.29]]) {
    const f = range(2470, 2940)
    chirp(at, 0.16, f * 0.8, f, 270, gain, pan)
    for (let i = 0; i < 5; i++) {
      chirp(at + 0.32 + i * 0.094, 0.081, f + 250, f - 80 * i, 190, gain * (1 - i * 0.14), pan)
    }
  }
  return [left, right]
})
