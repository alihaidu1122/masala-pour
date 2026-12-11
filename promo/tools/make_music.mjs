// Synthesises a short, upbeat, copyright-free loop for the promo videos.
// Usage: node tools/make_music.mjs public/music_bazaar.wav 24 [bazaar|chill|hype]
// A plucked melody in a bright Indian-flavoured scale (Bilawal / major with a
// flat seventh touch), a tabla-like drum pattern and a soft bass.
import { writeFileSync } from 'node:fs';

const out = process.argv[2] ?? 'public/music_bazaar.wav';
const seconds = Number(process.argv[3] ?? 24);
const rate = 44100;
const style = process.argv[4] ?? 'bazaar';
const bpm = { bazaar: 112, chill: 84, hype: 128 }[style] ?? 112;
const beat = 60 / bpm;
const n = Math.floor(seconds * rate);
const L = new Float32Array(n);
const R = new Float32Array(n);

const midi = (m) => 440 * Math.pow(2, (m - 69) / 12);

function add(buf, start, data, gain = 1) {
  const s = Math.floor(start * rate);
  for (let i = 0; i < data.length && s + i < n; i++) buf[s + i] += data[i] * gain;
}
function both(start, data, gain = 1, pan = 0) {
  add(L, start, data, gain * (1 - Math.max(0, pan)));
  add(R, start, data, gain * (1 + Math.min(0, pan)));
}

// Plucked string (Karplus–Strong), sitar-ish when slightly detuned.
function pluck(freq, dur, bright = 0.996) {
  const len = Math.floor(dur * rate);
  const period = Math.max(2, Math.round(rate / freq));
  const ring = new Float32Array(period).map(() => Math.random() * 2 - 1);
  const outBuf = new Float32Array(len);
  let idx = 0;
  for (let i = 0; i < len; i++) {
    const a = ring[idx], b = ring[(idx + 1) % period];
    const v = bright * 0.5 * (a + b);
    ring[idx] = v;
    outBuf[i] = a;
    idx = (idx + 1) % period;
  }
  return outBuf;
}

// Tabla-like drums: a pitched "dha" (low, bending) and "na" (high ring).
function drum(f0, f1, dur, noise = 0.15) {
  const len = Math.floor(dur * rate);
  const d = new Float32Array(len);
  let ph = 0;
  for (let i = 0; i < len; i++) {
    const t = i / rate;
    const f = f1 + (f0 - f1) * Math.exp(-t * 30);
    ph += (2 * Math.PI * f) / rate;
    const env = Math.exp(-t * (8 / dur));
    d[i] = (Math.sin(ph) + noise * (Math.random() * 2 - 1) * Math.exp(-t * 60)) * env;
  }
  return d;
}

function bass(freq, dur) {
  const len = Math.floor(dur * rate);
  const d = new Float32Array(len);
  for (let i = 0; i < len; i++) {
    const t = i / rate;
    const env = Math.min(1, t * 80) * Math.exp(-t * 3);
    d[i] = (Math.sin(2 * Math.PI * freq * t) + 0.3 * Math.sin(4 * Math.PI * freq * t)) * env;
  }
  return d;
}

function shaker(dur) {
  const len = Math.floor(dur * rate);
  const d = new Float32Array(len);
  let last = 0;
  for (let i = 0; i < len; i++) {
    const t = i / rate;
    const w = Math.random() * 2 - 1;
    const hp = w - last;
    last = w;
    d[i] = hp * Math.exp(-t * 45);
  }
  return d;
}

// D major-ish with a flat 7 (C natural) for colour.
const root = { bazaar: 62, chill: 57, hype: 64 }[style] ?? 62; // D4 / A3 / E4
const scale = style === 'chill'
  ? [0, 2, 3, 7, 8, 10, 12, 14] // soft minor (Asavari-like)
  : [0, 2, 4, 7, 9, 10, 12, 14];
const melodies = {
  bazaar: [
    0, 2, 4, 3, 4, -1, 2, 1,
    0, 2, 4, 6, 4, 3, 2, -1,
    4, 3, 4, 6, 7, 6, 4, 3,
    2, 4, 3, 2, 1, 0, -1, -1,
  ],
  chill: [
    4, -1, 3, -1, 2, -1, -1, -1,
    0, -1, 2, 3, 2, -1, -1, -1,
    4, -1, 5, -1, 4, 3, 2, -1,
    3, -1, 2, -1, 0, -1, -1, -1,
  ],
  hype: [
    0, 0, 4, 0, 5, 4, 3, 2,
    0, 0, 4, 0, 6, 5, 4, -1,
    7, 6, 4, 6, 7, 6, 4, 3,
    2, 3, 4, 3, 2, 1, 0, -1,
  ],
};
const melody = melodies[style] ?? melodies.bazaar;
const chords = style === 'chill' ? [0, -4, -2, -5] : [0, -5, -3, -7];

const bars = Math.ceil(seconds / (beat * 4));
for (let bar = 0; bar < bars; bar++) {
  const t0 = bar * beat * 4;
  const intro = bar === 0;
  // Drums: dha . na dha | na . dha na
  const pattern = style === 'chill'
    ? [[0, 'dha'], [1.5, 'na'], [2.5, 'dha'], [3.5, 'na']]
    : style === 'hype'
      ? [[0, 'dha'], [0.5, 'na'], [1, 'dha'], [1.5, 'na'], [1.75, 'na'],
         [2, 'dha'], [2.5, 'na'], [3, 'dha'], [3.25, 'na'], [3.5, 'dha'], [3.75, 'na']]
      : [[0, 'dha'], [0.75, 'na'], [1, 'dha'], [1.5, 'na'],
         [2, 'dha'], [2.75, 'na'], [3, 'dha'], [3.5, 'na']];
  for (const [b, k] of pattern) {
    if (intro && b < 2) continue;
    const d = k === 'dha' ? drum(150, 70, 0.35) : drum(520, 480, 0.18, 0.3);
    both(t0 + b * beat, d, k === 'dha' ? 0.55 : 0.22, k === 'dha' ? 0 : 0.3);
  }
  for (let e = 0; e < 8; e++) {
    both(t0 + e * beat * 0.5, shaker(0.08), e % 2 ? 0.05 : 0.09, -0.4);
  }
  // Bass on the chord root.
  const ch = chords[bar % chords.length];
  if (!intro) {
    both(t0, bass(midi(root - 24 + ch), beat * 1.8), 0.35);
    both(t0 + beat * 2.5, bass(midi(root - 24 + ch), beat * 1.2), 0.25);
  }
  // Melody: eighth notes.
  for (let e = 0; e < 8; e++) {
    const step = melody[(bar * 8 + e) % melody.length];
    if (step < 0) continue;
    const m = root + scale[step];
    both(t0 + e * beat * 0.5, pluck(midi(m), style === 'chill' ? 1.4 : 0.6), 0.32, (e % 2 ? 0.25 : -0.25));
    // A soft octave shimmer every other note.
    if (e % 2 === 0) both(t0 + e * beat * 0.5 + 0.012, pluck(midi(m + 12), 0.4, 0.993), 0.1, 0.4);
  }
}

// Fade in/out and normalise.
const fadeIn = 0.3 * rate, fadeOut = 1.5 * rate;
let peak = 0;
for (let i = 0; i < n; i++) {
  const g = Math.min(1, i / fadeIn, (n - i) / fadeOut);
  L[i] *= g; R[i] *= g;
  peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i]));
}
const norm = 0.85 / (peak || 1);

const buf = Buffer.alloc(44 + n * 4);
buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 4, 4); buf.write('WAVE', 8);
buf.write('fmt ', 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20);
buf.writeUInt16LE(2, 22); buf.writeUInt32LE(rate, 24); buf.writeUInt32LE(rate * 4, 28);
buf.writeUInt16LE(4, 32); buf.writeUInt16LE(16, 34);
buf.write('data', 36); buf.writeUInt32LE(n * 4, 40);
for (let i = 0; i < n; i++) {
  buf.writeInt16LE(Math.round(Math.max(-1, Math.min(1, L[i] * norm)) * 32767), 44 + i * 4);
  buf.writeInt16LE(Math.round(Math.max(-1, Math.min(1, R[i] * norm)) * 32767), 46 + i * 4);
}
writeFileSync(out, buf);
console.log(`wrote ${out} (${seconds}s, ${style}, ${bpm} bpm)`);
