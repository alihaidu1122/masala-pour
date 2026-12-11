import { build } from '../build';
import data from './data/v01.json';

/** Day 1: beat the clock on level 22 (timed), solved in par. */
export const v01 = build({
  id: 'v01-beat-the-clock',
  clip: 'clips/v01_raw.mov',
  analysis: data,
  speed: 1.6,
  segments: [
    { from: 7.45, to: 7.95, rate: 0.25, dim: true },
    { from: 7.95, to: 9.7, rate: 1.6 },
    { from: 22.6, to: 26.7, rate: 1.6 },
    { from: 42.0, to: 48.3, rate: 1.6 },
    { from: 62.5, to: 67.9, rate: 1.6 },
    { from: 82.4, to: 85.1, rate: 1.6 },
    { from: 85.1, to: 86.3, rate: 0.7 },
    { from: 86.28, to: 86.33, rate: 0.03 },
  ],
  hook: { text: 'Can you beat the clock?', gold: ['clock?'], emoji: '⏱️', sub: '7 jars • 5 spices • zero mistakes' },
  captions: [
    { at: 'start', dur: 2.4, text: 'Every move counts 🤫', gold: ['counts'] },
    { at: { frac: 0.3 }, dur: 2.6, text: 'One spice per jar 🫙', gold: ['One', 'spice'] },
    { at: { frac: 0.6 }, dur: 2.6, text: 'Clock is ticking… ⏱️', gold: ['ticking…'] },
    { at: 'final', dur: 2.2, text: 'Last pour… 😬', gold: ['Last'] },
  ],
  stamp: 'PERFECT!',
  music: 'bazaar',
});
