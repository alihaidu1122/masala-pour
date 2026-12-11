import { build, Idea } from '../build';
import { Analysis } from '../types';
import { v01 } from './v01';

/** Days 2–10. Timing data comes from tools/analyze.py (src/videos/data). */
import all from './data';

const data = (n: string): Analysis => {
  const d = (all as Record<string, Analysis>)[n];
  if (!d) throw new Error(`No timing data for ${n}: run tools/analyze.py`);
  return d;
};

const ideas: Omit<Idea, 'analysis'>[] = [
  {
    id: 'v02-only-1-percent',
    clip: 'clips/v02_raw.mov',
    speed: 1.7,
    hook: { text: 'Only 1% can solve this level', gold: ['1%'], emoji: '🧠', sub: 'HARD • 10 jars • 1 locked jar 🔒' },
    captions: [
      { at: 'start', dur: 2.2, text: 'No hints. No undo. 😤', gold: ['No'] },
      { at: { frac: 0.33 }, dur: 2.4, text: 'That jar is locked 🔒', gold: ['locked'] },
      { at: { frac: 0.66 }, dur: 2.4, text: '8 spices… 8 jars 🫙', gold: ['8'] },
      { at: 'final', dur: 2.0, text: 'Last one… 😱', gold: ['Last'] },
    ],
    stamp: 'GENIUS!',
    music: 'hype',
    tagline: 'Are you in the 1%? 🧠',
  },
  {
    id: 'v03-mystery-spices',
    clip: 'clips/v03_raw.mov',
    speed: 1.6,
    hook: { text: "What's hiding under the ???", gold: ['???'], emoji: '👀', sub: 'Mystery spices • 9 jars' },
    captions: [
      { at: 'start', dur: 2.4, text: "You can't see the bottom 🙈", gold: ["can't"] },
      { at: { frac: 0.35 }, dur: 2.4, text: 'Pour to reveal ✨', gold: ['reveal'] },
      { at: { frac: 0.7 }, dur: 2.4, text: 'Almost sorted 😮‍💨', gold: ['Almost'] },
      { at: 'final', dur: 2.0, text: 'The final reveal 👀', gold: ['final'] },
    ],
    stamp: 'REVEALED!',
    music: 'bazaar',
  },
  {
    id: 'v04-find-the-key',
    clip: 'clips/v04_raw.mov',
    speed: 1.6,
    hook: { text: 'Can you unlock the jar?', gold: ['unlock'], emoji: '🔑', sub: 'Turmeric Palace • Level 81' },
    captions: [
      { at: 'start', dur: 2.4, text: 'That jar is LOCKED 🔒', gold: ['LOCKED'] },
      { at: { frac: 0.35 }, dur: 2.6, text: 'Pack its key spice to open it', gold: ['key'] },
      { at: { frac: 0.7 }, dur: 2.4, text: 'Unlocked! Keep going ✨', gold: ['Unlocked!'] },
      { at: 'final', dur: 2.0, text: 'Final jar… 🤞', gold: ['Final'] },
    ],
    stamp: 'UNLOCKED!',
    music: 'bazaar',
  },
  {
    id: 'v05-relaxing-night',
    clip: 'clips/v05_raw.mov',
    speed: 1.55,
    hook: { text: 'The most relaxing puzzle before bed', gold: ['relaxing'], emoji: '🌙', sub: 'Sound on 🔊' },
    captions: [
      { at: 'start', dur: 2.6, text: 'Pour… 🫙', gold: ['Pour…'] },
      { at: { frac: 0.3 }, dur: 2.6, text: '…and pour again 🌶️', gold: ['again'] },
      { at: { frac: 0.62 }, dur: 2.8, text: 'So satisfying 😌', gold: ['satisfying'] },
      { at: 'final', dur: 2.2, text: 'Wait for it…', gold: ['Wait'] },
    ],
    stamp: 'SO CALM',
    music: 'chill',
    tagline: 'Your calm spice puzzle 🌙',
  },
  {
    id: 'v06-oddly-satisfying',
    clip: 'clips/v06_raw.mov',
    speed: 1.8,
    hook: { text: 'Oddly satisfying spice sort', gold: ['satisfying'], emoji: '😍', sub: '11 jars • 9 spices' },
    captions: [
      { at: 'start', dur: 2.4, text: 'Watch every jar fill up 🫙', gold: ['every'] },
      { at: { frac: 0.35 }, dur: 2.4, text: 'Rose • Saffron • Cardamom 🌸', gold: ['Rose'] },
      { at: { frac: 0.7 }, dur: 2.2, text: 'Nearly there…', gold: ['Nearly'] },
      { at: 'final', dur: 2.0, text: 'The final pour 🤌', gold: ['final'] },
    ],
    stamp: 'SATISFYING!',
    music: 'bazaar',
  },
  {
    id: 'v07-rainy-day',
    clip: 'clips/v07_raw.mov',
    speed: 1.7,
    hook: { text: 'Rainy day? Sort some spices', gold: ['Rainy'], emoji: '🌧️', sub: 'Mint Harbor • Level 161' },
    captions: [
      { at: 'start', dur: 2.4, text: 'Cosy rain + puzzle = 😌', gold: ['Cosy'] },
      { at: { frac: 0.35 }, dur: 2.4, text: '9 spices. 11 jars.', gold: ['9', '11'] },
      { at: { frac: 0.7 }, dur: 2.4, text: "Don't block the jars! 😬", gold: ['block'] },
      { at: 'final', dur: 2.0, text: 'Last one…', gold: ['Last'] },
    ],
    stamp: 'COSY WIN!',
    music: 'chill',
  },
  {
    id: 'v08-super-hard-speedrun',
    clip: 'clips/v08_raw.mov',
    speed: 2.6,
    hook: { text: 'Level 200 SUPER HARD speedrun', gold: ['SUPER', 'HARD'], emoji: '🔥', sub: '12 jars • 10 spices' },
    captions: [
      { at: 'start', dur: 2.2, text: 'No mistakes allowed 😤', gold: ['No'] },
      { at: { frac: 0.33 }, dur: 2.2, text: 'Halfway there… 🧠', gold: ['Halfway'] },
      { at: { frac: 0.66 }, dur: 2.2, text: 'My brain hurts 🫠', gold: ['brain'] },
      { at: 'final', dur: 2.0, text: 'FINAL MOVE 😱', gold: ['FINAL'] },
    ],
    stamp: 'CLEARED!',
    music: 'hype',
    tagline: 'Can you beat Level 200? 🔥',
  },
  {
    id: 'v09-wait-for-it',
    clip: 'clips/v09_raw.mov',
    speed: 2.1,
    hook: { text: 'Wait for the last jar…', gold: ['last'], emoji: '😱', sub: 'Golden Souk • Level 273' },
    captions: [
      { at: 'start', dur: 2.2, text: 'Watch till the end 👀', gold: ['end'] },
      { at: { frac: 0.35 }, dur: 2.2, text: '12 jars at once 🤯', gold: ['12'] },
      { at: { frac: 0.7 }, dur: 2.2, text: 'Almost… almost…', gold: ['Almost…'] },
      { at: 'final', dur: 2.0, text: 'NOW 😱', gold: ['NOW'] },
    ],
    stamp: 'WOW!',
    music: 'hype',
  },
  {
    id: 'v10-level-11-vs-289',
    clip: 'clips/v10a_raw.mov',
    speed: 1,
    hook: { text: 'Level 11 vs Level 289', gold: ['289'], emoji: '⚔️', sub: 'Which one could you solve?' },
    captions: [
      { at: 'start', dur: 3.0, text: 'Easy vs IMPOSSIBLE 🤯', gold: ['IMPOSSIBLE'] },
      { at: { frac: 0.55 }, dur: 3.2, text: 'Comment your level 👇', gold: ['level'] },
    ],
    stamp: 'YOUR TURN!',
    music: 'hype',
    tagline: 'From easy to impossible 🤯',
  },
];

const compare: Record<string, () => Idea['compare']> = {
  'v10-level-11-vs-289': () => ({
    clip: 'clips/v10b_raw.mov',
    analysis: data('v10b'),
    labelA: 'LEVEL 11 😌',
    labelB: 'LEVEL 289 🤯',
  }),
};

export const videos = [
  v01,
  ...ideas.map((i) => {
    const key = i.id.slice(0, i.id.indexOf('-'));
    return build({
      ...i,
      analysis: data(key === 'v10' ? 'v10a' : key),
      compare: compare[i.id]?.(),
    });
  }),
];
