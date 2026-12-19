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

function sound(name, length, score, space = 0.12, folder = 'audio/night', loop = false) {
  samples = new Float32Array(Math.ceil(length * rate))
  score()
  // Short early reflections followed by a diffuse tail, with a clean release.
  let peak = 0
  for (let i = 0; i < samples.length; ++i) {
    for (const delay of [727, 1381, 2503]) {
      if (i >= delay) samples[i] += space * samples[i - delay]
    }
    if (!loop) samples[i] *= Math.min(1, (samples.length - i - 1) / (rate * 0.025))
    peak = Math.max(peak, Math.abs(samples[i]))
  }
  for (let i = 0; i < samples.length; ++i) samples[i] *= 0.76 / peak
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', String(rate),
    '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', folder + '/' + name + '.ogg'],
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

// A small shore break. The low wash carries through the wave's 0.44 s
// travel, then the finer bubbles linger as the water draws back.
function tide() {
  seed = 4721
  sound('tide', 0.86, () => {
    // Overlapping, quickly damped bubbles blend into foam without distinct drips.
    for (let i = 0; i < 1350; i++) {
      const t = 0.8 * (1 + random()) / 2
      const hz = (270 + 530 * t) * 2 ** (1.3 * (1 + random()))
      tone(t, 0.012 + 18 / hz, hz, 0.1 + 0.07 * random(), hz * 1.12, 0.001)
    }
    let wash = 0, low = 0, foam = 0
    for (let i = 0; i < samples.length; i++) {
      const t = i / rate
      const swell = Math.sin(Math.PI / 2 * Math.min(1, t / 0.14, (0.86 - t) / 0.48)) ** 2
      wash += 0.084 * (random() - wash)
      low += 0.025 * (wash - low)
      foam += 0.38 * (random() - foam)
      const crest = Math.sin(Math.PI * Math.min(1, t / 0.68)) ** 2
      samples[i] = swell * ((wash - low) * (2.2 - 1.9 * t) +
        (samples[i] + 0.17 * foam) * (0.38 + 0.62 * crest))
    }
  }, 0.05)
}
if (process.argv.includes('--tide')) {
  tide()
  process.exit(0)
}

// Recirculating kiln air. Overlap the ends so a long boss lock has no seam.
function sunspire() {
  seed = 2612
  sound('solar_lance', 4, () => {
    const overlap = rate / 2
    let wind = 0, bass = 0, floor = 0, hiss = 0, flutter = 0
    for (let i = 0; i < samples.length + overlap; i++) {
      const t = i / rate
      wind += 0.092 * (random() - wind)
      bass += 0.021 * (wind - bass)
      floor += 0.009 * (bass - floor)
      hiss += 0.37 * (random() - hiss)
      flutter += 0.002 * (random() - flutter)
      const body = 4 * (bass - floor) + 0.66 * (wind - bass) + 0.069 * hiss
      const pulse = 0.83 + 0.1 * Math.sin(tau * 3.25 * t) + 3 * flutter
      const fade = Math.min(1, i / overlap, (samples.length + overlap - i) / overlap)
      samples[i % samples.length] += Math.sqrt(fade) * pulse * Math.tanh(1.45 * body)
    }
  }, 0, 'audio/night', true)
  sound('solar_vent', 0.63, () => {
    air(0, 0.56, 0.8, 0.075, 0.04)
    air(0.035, 0.49, 0.23, 0.44, 0.06)
    sparks(0.03, 0.38, 14, 0.08)
  }, 0.065)
}
if (process.argv.includes('--sunspire')) {
  sunspire()
  process.exit(0)
}

// A little two-breath purr. Irregular pulses excite a warm hollow wooden body.
function cindercoil() {
  seed = 2611
  sound('coil_rumble', 0.74, () => {
    for (const [start, duration, gain, pitch] of [[0, 0.41, 0.9, 104], [0.18, 0.51, 0.64, 90]]) {
      let voice = 0, throat = 0, breath = 0
      layer(start, duration, gain, 0.083, (t, u) => {
        voice += tau / rate * (pitch + 26 * Math.sin(5.2 * u) - 18 * u + 2.5 * Math.sin(97 * t))
        throat += tau / rate * (24 + 4.8 * Math.sin(6 * u))
        breath += 0.071 * (random() - breath)
        const pulse = 0.62 + 0.38 * Math.sin(throat + 0.35 * Math.sin(voice))
        return pulse * (0.56 * Math.sin(voice) + 0.27 * Math.sin(2 * voice) +
          0.14 * Math.sin(3 * voice) + 0.6 * breath)
      })
    }
    air(0.06, 0.54, 0.13, 0.045, 0.1)
  }, 0.08)
  sound('coil_sweep', 1.16, () => {
    air(0, 0.86, 0.8, 0.039, 0.19)
    air(0.06, 0.78, 0.23, 0.22, 0.13)
    tone(0.08, 0.41, 123, 0.13, 48, 0.12)
    air(0.29, 0.84, 0.34, 0.063, 0.17)
    sparks(0.16, 0.83, 27, 0.064)
  }, 0.1)
}
if (process.argv.includes('--cindercoil')) {
  cindercoil()
  process.exit(0)
}

// A breath in as the eye opens, then a low, bending resonance at the vortex.
// Keep an independent seed so rendering Eclipse never changes other clips.
function eclipse() {
  seed = 2543
  sound('eclipse_cast', 0.71, () => {
    air(0, 0.52, 0.45, 0.08, 0.16)
    tone(0, 0.62, 147, 0.56, 247, 0.19)
    tone(0.05, 0.56, 293.66, 0.22, 495, 0.15)
    bell(0.02, 880, 0.03, 0.48)
    samples.reverse()
  }, 0.16)
  sound('eclipse_pull', 1.14, () => {
    tone(0, 1.1, 98, 0.72, 44, 0.09)
    tone(0.012, 0.87, 196, 0.3, 88, 0.11)
    tone(0.02, 0.68, 294, 0.14, 132, 0.12)
    air(0, 0.94, 0.35, 0.038, 0.12)
    air(0.11, 0.65, 0.09, 0.14, 0.12)
  }, 0.19)
}
if (process.argv.includes('--eclipse')) {
  eclipse()
  process.exit(0)
}

// A widening band of breath over the low pressure wave. No sustained note.
function frost(name = 'pulse', weight = 0.54, breath = 1.25, ice = 0.21, folder) {
  seed = 2713
  sound(name, 0.83, () => {
    air(0, 0.65, 0.82, 0.025, 0.045)
    tone(0, 0.41, 119, weight, 42, 0.048)
    tone(0.014, 0.38, 173, weight * 0.29, 68, 0.06)
    let low = 0, band = 0
    layer(0.008, 0.75, breath, 0.105, (t, u) => {
      const hz = 340 + 970 * Math.sin(Math.PI * Math.min(u * 1.7, 1)) + 280 * u
      const f = 2 * Math.sin(Math.PI * hz / rate)
      low += f * band
      band += f * (random() - low - 0.75 * band)
      return band
    })
    air(0.032, 0.57, 0.24 * breath, 0.21, 0.09)
    for (let i = 0; i < 20; i++) {
      const u = (random() + 1) / 2
      air(0.09 + u * 0.39, 0.016 + u * 0.045, ice * (1 - u), 0.44, 0.002)
    }
  }, 0.09, folder)
}

if (process.argv.includes('--pulse')) {
  frost()
  frost('pulse_deep', 1.45, 0.52, 0.04, 'tests/woodland')
  frost('pulse_ice', 0.16, 0.9, 1.4, 'tests/woodland')
  process.exit(0)
}

// The lens releases a narrow rush of air that sweeps down and opens out.
// The short, sliding harmonics fade with it, without a metallic ring.
function beam(name = 'watchlight', light = 0.84, depth = 0.12, speed = 15, folder) {
  seed = 3389
  sound(name, 0.59, () => {
    let low = 0, band = 0, phase = 0
    layer(0, 0.56, 1, 0.025, (t, u) => {
      const hz = 345 + 1650 * Math.exp(-speed * t)
      const f = 2 * Math.sin(Math.PI * hz / rate)
      low += f * band
      band += f * (random() - low - (0.35 + u) * band)
      phase += tau * hz / (rate * 2)
      return band + light * (Math.sin(phase) + 0.28 * Math.sin(2 * phase))
    })
    air(0.004, 0.52, 0.33, 0.085, 0.037)
    air(0.015, 0.56, depth, 0.023, 0.042)
    tone(0.005, 0.31, 165, depth * 0.65, 72, 0.034)
  }, 0.065, folder)
}

if (process.argv.includes('--beam')) {
  beam()
  beam('beam_silk', 0.29, 0.32, 19, 'tests/woodland')
  beam('beam_dusk', 0.06, 1.15, 36, 'tests/woodland')
  process.exit(0)
}

// Two wing beats as the Charger opens up, then a short carapace snap
// when its aim locks. Keep the attack distinct from tower shots in rain.
function charger() {
  seed = 3821
  sound('track', 0.49, () => {
    for (const t of [0, 0.19]) {
      air(t, 0.28, 0.85, 0.075, 0.042)
      air(t + 0.035, 0.19, 0.28, 0.29, 0.023)
      tone(t, 0.24, 180, 0.34, 325, 0.028)
      tone(t, 0.18, 340, 0.1, 620, 0.022)
    }
  }, 0.06)
  sound('lock', 0.34, () => {
    air(0, 0.17, 0.52, 0.1, 0.018)
    for (const t of [0, 0.075]) {
      air(t, 0.063, 0.58, 0.45, 0.004)
      tone(t, 0.102, 820, 0.56, 345, 0.005)
      tone(t, 0.15, 410, 0.8, 165, 0.007)
    }
    air(0.085, 0.25, 0.43, 0.065, 0.019)
  }, 0.095)
}

// The close thunderclap, low weather roll and brief electrical snap all
// finish before the next Thunderstorm strike at 1.2 seconds.
function lightning() {
  const mix = [
    '[0:a]asetrate=27800,aresample=32000,lowpass=f=3200,volume=0.95[clap]',
    '[1:a]atrim=end=1.16,lowpass=f=430,volume=1.0,afade=t=in:d=0.055,afade=t=out:st=0.32:d=0.84[roll]',
    '[2:a]atrim=end=0.18,lowpass=f=4900,volume=0.46,afade=t=out:st=0.065:d=0.11[crack]',
    '[clap][roll][crack]amix=inputs=3:normalize=0,highpass=f=38,alimiter=limit=0.84:level=false:latency=true',
  ]
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', 'tests/woodland/chain.ogg',
    '-i', 'audio/forest/thunder.ogg', '-i', 'tests/woodland/fork.ogg',
    '-filter_complex', mix.join(';'), '-ar', String(rate), '-ac', '1',
    '-c:a', 'libvorbis', '-q:a', '6', 'audio/night/lightning.ogg'])
}

if (process.argv.includes('--lightning')) {
  lightning()
  process.exit(0)
}

if (process.argv.includes('--charger')) {
  charger()
  process.exit(0)
}

// Keep the seed for later clips unchanged when replacing a legacy sound.
function replaceClip(render, ...oldNoiseLengths) {
  for (const length of oldNoiseLengths) {
    for (let i = 0; i < length * rate; i++) random()
  }
  const nextSeed = seed
  render()
  seed = nextSeed
}

sound('shot', 0.2, () => {
  air(0, 0.045, 1.2, 0.64)
  tone(0, 0.115, 465, 0.78, 110)
  tone(0.006, 0.16, 210, 0.85, 105)
  bell(0.004, 1070, 0.28, 0.13)
}, 0.06)
replaceClip(frost, 0.39)
sound('charge', 0.32, () => {
  for (const t of [0, 0.079, 0.141, 0.19, 0.227]) {
    air(t, 0.034, 0.9, 0.38)
    tone(t, 0.05, 510 + t * 1720, 0.4)
  }
  tone(0, 0.49, 220, 0.47, 1260, 0.15)
})
replaceClip(beam, 0.085, 0.36, 0.07)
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
replaceClip(charger, 0.053, 0.053)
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
lightning()
eclipse()
cindercoil()
tide()
sunspire()
