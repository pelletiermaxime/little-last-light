// Render just the two stereo Shadow Strike cues from the project root.
import { execFileSync } from 'node:child_process'

const rate = 32000, tau = 2 * Math.PI
let seed = 981
function noise() {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
  return seed / 2147483648 - 1
}

function render(name, seconds, impact) {
  const frames = seconds * rate
  const samples = Buffer.alloc(4 * frames)
  for (let side = 0; side < 2; side++) {
    const echo = new Float32Array(frames)
    let p = 0, q = 0, air = 0, rumble = 0
    for (let i = 0; i < frames; i++) {
      const t = i / rate, u = t / seconds
      air += 0.32 * (noise() - air)
      rumble += 0.037 * (air - rumble)
      let v
      if (!impact) {
        p += tau * (115 + 65 * u + 150 * u * u) / rate
        q += tau * (351 + 560 * u * u + side * 1.25) / rate
        const pulse = (0.5 + 0.5 * Math.cos(tau * (1.3 * t + 1.6 * u * u))) ** 3
        v = (0.12 + 0.28 * u) * Math.min(1, 13 * t) * (0.73 + 0.27 * pulse) *
          (0.54 * Math.sin(p) + 0.2 * Math.sin(2 * p + 0.07 * Math.sin(41 * t)) +
           0.35 * Math.sin(q) + 0.45 * (air - rumble) + rumble)
      } else {
        p += tau * (44 + 170 * Math.exp(-t * 27)) / rate
        q += tau * (95 + 480 * Math.exp(-t * 14) + side * 0.6) / rate
        v = Math.min(1, t * 380) *
          (0.47 * Math.sin(p) * Math.exp(-6 * t) + 0.22 * Math.sin(q) * Math.exp(-10 * t) +
           0.55 * air * Math.exp(-13 * t) + 1.2 * rumble * Math.exp(-4 * t))
      }
      v += 0.18 * (echo[i - 1733 - side * 330] || 0) - 0.13 * (echo[i - 2911 + side * 309] || 0)
      echo[i] = v
      samples.writeInt16LE(Math.round(31000 * Math.tanh(v) * Math.min(1, (seconds - t) * 24)), 4 * i + side * 2)
    }
  }
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 's16le', '-ar', String(rate),
    '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', 'audio/night/' + name + '.ogg'],
  { input: samples })
}

render('shadow_rise', 2.5, false)
render('shadow_burst', 0.88, true)
