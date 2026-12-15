// Run from the project root with Node and FFmpeg. All synthesis happens offline.
import { mkdirSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

const rate = 32000, tau = Math.PI * 2
mkdirSync('audio/night', { recursive: true })
let seed = 1901, samples
function random() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
  return seed / 2147483648 - 1
}

function sound(name, length, score, space = 0.12) {
  samples = new Float32Array(Math.ceil(length * rate))
  score()
  // Short early reflections followed by a diffuse tail, with a clean release.
  let peak = 0
  for (let i = 0; i < samples.length; ++i) {
    for (const delay of [727, 1381, 2503]) {
      if (i >= delay) samples[i] += space * samples[i - delay]
    }
    samples[i] *= Math.min(1, (samples.length - i - 1) / (rate * 0.025))
    peak = Math.max(peak, Math.abs(samples[i]))
  }
  for (let i = 0; i < samples.length; ++i) samples[i] *= 0.76 / peak
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', 'audio/night/' + name + '.ogg'],
  { input: Buffer.from(samples.buffer) })
}

function layer(start, length, gain, attack, wave) {
  const first = Math.round(start * rate)
  for (let i = first; i < Math.min(samples.length, first + length * rate); ++i) {
    const t = (i - first) / rate, u = t / length
    const envelope = Math.min(1, t / attack) * Math.exp(-4 * u) * (1 - u * u)
    samples[i] += gain * envelope * wave(t, u)
  }
}

function tone(at, duration, hz, gain = 1, end = hz, attack = 0.003) {
  layer(at, duration, gain, attack, (t, u) => Math.sin(tau * t * (hz + (end - hz) * u / 2)))
}

// Filtered noise, from a short wooden snap through to a low gust of air.
function air(at, duration, gain, color, attack = 0.002) {
  let lo = 0, hi = 0
  layer(at, duration, gain, attack, (_, u) => {
    const a = color * (1 - 0.78 * u)
    lo += a * (random() - lo)
    hi += a * 0.14 * (lo - hi)
    return (lo - hi) / Math.sqrt(a)
  })
}

function bell(at, hz, gain = 1, duration = 1) {
  for (const [ratio, amount, decay] of [[1, 1, 1], [2.01, 0.32, 0.6], [2.71, 0.21, 0.31], [4.08, 0.085, 0.25]]) {
    tone(at, duration * decay, hz * ratio, gain * amount, hz * ratio * 0.996, 0.005)
  }
}

function sparks(at, duration, count, gain) {
  for (let i = 0; i < count; ++i) {
    const t = (1 + random()) * 0.5
    air(at + duration * t, 0.016 + 0.009 * random(), gain * (1 - t), 0.71)
  }
}

sound('shot', 0.2, () => {
  air(0, 0.045, 1.2, 0.64)
  tone(0, 0.115, 465, 0.78, 110)
  tone(0.006, 0.16, 210, 0.85, 105)
  bell(0.004, 1070, 0.28, 0.13)
}, 0.06)
sound('pulse', 0.72, () => {
  bell(0, 587.33, 0.6, 0.62)
  tone(0, 0.44, 293.66, 0.65, 294, 0.021)
  bell(0.045, 880, 0.4, 0.49)
  air(0, 0.39, 0.46, 0.14, 0.062)
})
sound('charge', 0.32, () => {
  for (const t of [0, 0.079, 0.141, 0.19, 0.227]) {
    air(t, 0.034, 0.9, 0.38)
    tone(t, 0.05, 510 + t * 1720, 0.4)
  }
  tone(0, 0.49, 220, 0.47, 1260, 0.15)
})
sound('watchlight', 0.56, () => {
  air(0, 0.085, 2, 0.88)
  air(0.008, 0.36, 1.1, 0.12)
  tone(0, 0.19, 248, 1.25, 42)
  bell(0.012, 1479.98, 0.52, 0.43)
  air(0.12, 0.07, 0.44, 0.39)
}, 0.19)
sound('coal', 0.45, () => {
  bell(0, 368, 1, 0.128)
  bell(0.009, 661, 0.55, 0.094)
  air(0, 0.16, 1, 0.26)
  air(0.05, 0.55, 1.4, 0.19, 0.12)
})
sound('burst', 0.65, () => {
  tone(0, 0.32, 155, 0.97, 36)
  air(0, 0.52, 1.8, 0.095)
  sparks(0, 0.4, 23, 0.78)
})
sound('bolt', 0.35, () => {
  tone(0, 0.21, 835, 0.69, 350)
  bell(0.01, 1174.66, 0.52, 0.31)
  air(0, 0.13, 0.65, 0.47)
})
sound('hit', 0.11, () => {
  air(0, 0.08, 1.2, 0.22)
  tone(0, 0.08, 235, 0.8, 90)
}, 0.025)
sound('pop', 0.25, () => {
  air(0, 0.24, 0.94, 0.11)
  tone(0, 0.11, 310, 0.84, 65)
  tone(0.016, 0.1, 167, 0.72, 60)
})
sound('pickup', 0.68, () => {
  bell(0, 659.26, 0.82, 0.42)
  bell(0.081, 987.77, 0.79, 0.55)
})
sound('kindling', 1.23, () => {
  air(0, 1.18, 1.6, 0.094, 0.15)
  sparks(0.06, 1.04, 59, 0.94)
  tone(0, 0.83, 98, 0.5, 294, 0.12)
})
sound('flare', 1.13, () => {
  air(0, 0.32, 1.2, 0.38, 0.06)
  air(0.095, 0.96, 1.7, 0.082)
  tone(0.095, 0.58, 132, 1.1, 39)
  sparks(0.1, 0.7, 43, 0.9)
}, 0.17)
sound('stillness', 1.55, () => {
  air(0, 1.35, 1.7, 0.036, 0.093)
  for (const [i, f] of [1760, 1318.51, 880, 659.26, 440].entries()) bell(i * 0.064, f, 0.61, 1.2)
}, 0.2)
sound('track', 0.49, () => {
  for (const t of [0, 0.21]) {
    tone(t, 0.24, 370, 0.87, 520, 0.018)
    tone(t, 0.24, 740, 0.47, 1040, 0.018)
  }
})
sound('lock', 0.34, () => {
  for (const t of [0, 0.095]) {
    air(t, 0.053, 0.63, 0.64)
    tone(t, 0.18, 932, 0.92, 878)
    tone(t, 0.16, 1397, 0.48)
  }
})
sound('rain_warning', 0.85, () => {
  air(0, 1.15, 1.25, 0.19, 0.35)
  for (const [i, f] of [1318.51, 987.77, 659.26].entries()) {
    tone(i * 0.24, 0.34, f, 0.69, f * 0.65)
  }
})
// Related three-note calls, descending into a lower register at each boss.
for (const [name, notes] of Object.entries({
  drencher: [220, 164.81, 146.83], rainkeeper: [174.61, 185, 123.47], snuffer: [110, 116.54, 73.42]
})) sound(name, 2.61, () => {
  for (const [i, f] of notes.entries()) {
    const t = [0, 0.38, 0.73][i]
    tone(t, 1.65, f, 1, f * 0.986, 0.08)
    tone(t, 1.31, f * 2.008, 0.54, f * 2, 0.074)
    bell(t, f * 3, 0.41, 1.5)
    air(t, 0.82, 0.42, 0.041)
  }
}, 0.2)
sound('collapse', 1.55, () => {
  tone(0, 0.7, 145, 0.79, 43)
  air(0, 1.4, 1.3, 0.065)
  sparks(0, 0.5, 27, 0.55)
  bell(0.31, 440, 0.65)
  bell(0.49, 659.26, 0.61)
  bell(0.69, 880, 0.42)
})
sound('extinguish', 2.6, () => {
  air(0, 0.18, 1.35, 0.48)
  tone(0, 0.52, 220, 0.56, 59)
  air(0.08, 2.42, 0.88, 0.037, 0.29)
  air(0.35, 2.1, 0.34, 0.085, 0.28)
})
sound('dawn', 3.6, () => {
  for (const [i, f] of [146.83, 220, 293.66, 369.99, 440, 587.33, 880].entries()) {
    const t = [0, 0.14, 0.36, 0.59, 0.74, 1.08, 1.44][i]
    bell(t, f, 0.48, 2.1)
    tone(t, 2.6, f, 0.6, f * 1.003, 0.18)
  }
}, 0.215)

// Separate the Sound Lab's CC0-based storm recordings into positional cues.
// Godot plays the roll once per volley and pans the short arcs to actual hits.
function stormClip(name, source, filter) {
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', 'tests/woodland/' + source + '.ogg',
    '-af', filter, '-ac', '1', '-ar', String(rate), '-c:a', 'libvorbis', '-q:a', '6',
    'audio/night/' + name + '.ogg'])
}
stormClip('stormglass', 'chain', 'lowpass=f=580,highpass=f=36,afade=t=in:d=0.035')
stormClip('storm_cast', 'charge', 'asetrate=23500,aresample=32000,lowpass=f=2700,afade=t=in:d=0.05,afade=t=out:st=0.31:d=0.14')
stormClip('storm_arc', 'fork', 'atrim=end=0.091,afade=t=out:st=0.066:d=0.024')
stormClip('storm_jump', 'fork', 'atrim=start=0.088:end=0.177,asetpts=PTS-STARTPTS,afade=t=in:d=0.004,afade=t=out:st=0.058:d=0.03')
