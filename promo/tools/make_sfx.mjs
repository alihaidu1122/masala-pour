// Synthesises short sound effects for the promo videos: whoosh, pop, tick.
// Usage: node tools/make_sfx.mjs public
import { writeFileSync } from 'node:fs';
const dir = process.argv[2] ?? 'public';
const rate = 44100;

function save(name, data) {
  let peak = 0;
  for (const v of data) peak = Math.max(peak, Math.abs(v));
  const norm = 0.9 / (peak || 1);
  const buf = Buffer.alloc(44 + data.length * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + data.length * 2, 4); buf.write('WAVE', 8);
  buf.write('fmt ', 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22); buf.writeUInt32LE(rate, 24); buf.writeUInt32LE(rate * 2, 28);
  buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34);
  buf.write('data', 36); buf.writeUInt32LE(data.length * 2, 40);
  data.forEach((v, i) => buf.writeInt16LE(Math.round(v * norm * 32767), 44 + i * 2));
  writeFileSync(`${dir}/${name}`, buf);
  console.log('wrote', name);
}

// Whoosh: noise through a sweeping low-pass, swelling then fading.
{
  const n = Math.floor(0.45 * rate), out = new Float32Array(n);
  let lp = 0;
  for (let i = 0; i < n; i++) {
    const t = i / n;
    const cut = 0.02 + 0.25 * Math.sin(Math.PI * t);
    lp += cut * ((Math.random() * 2 - 1) - lp);
    out[i] = lp * Math.sin(Math.PI * t) ** 1.5;
  }
  save('whoosh.wav', out);
}
// Pop: a quick pitch-dropping sine blip.
{
  const n = Math.floor(0.14 * rate), out = new Float32Array(n);
  let ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / rate;
    ph += (2 * Math.PI * (900 - 2600 * t)) / rate;
    out[i] = Math.sin(ph) * Math.exp(-t * 32);
  }
  save('pop.wav', out);
}
// Tick: a short wooden click for countdowns.
{
  const n = Math.floor(0.06 * rate), out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / rate;
    out[i] = (Math.sin(2 * Math.PI * 1800 * t) * 0.6 + (Math.random() * 2 - 1) * 0.4) * Math.exp(-t * 90);
  }
  save('tick.wav', out);
}
// Ding: bright bell for "PERFECT".
{
  const n = Math.floor(1.2 * rate), out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / rate;
    out[i] = (Math.sin(2 * Math.PI * 1320 * t) + 0.5 * Math.sin(2 * Math.PI * 2640 * t)
      + 0.25 * Math.sin(2 * Math.PI * 3960 * t)) * Math.exp(-t * 4);
  }
  save('ding.wav', out);
}
