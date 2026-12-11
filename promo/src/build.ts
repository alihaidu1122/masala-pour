import { Analysis, Caption, Music, Segment, VideoConfig } from './types';

/** The creative idea for one video; timing comes from its analysis. */
export type Idea = {
  id: string;
  clip: string;
  analysis: Analysis;
  /** Speed of the main gameplay part. */
  speed: number;
  hook: VideoConfig['hook'];
  captions: Caption[];
  stamp?: string;
  music: Music;
  tagline?: string;
  /** Replace the automatic cuts (for hand-played recordings). */
  segments?: Segment[];
  compare?: VideoConfig['compare'];
};

/**
 * Cuts an autoplay recording into: a frozen hook (2 s), the gameplay at
 * [speed], and a slow-motion finale that lands on the win.
 */
export function build(idea: Idea): VideoConfig {
  const a = idea.analysis;
  const first = a.pours[0];
  const last = a.pours[a.pours.length - 1];
  const finaleFrom = Math.max(first + 1, last - 0.9);
  // Hook: half a second just before the first pour, slowed to 2 s.
  const hookTo = Math.max(0.5, first - 0.25);
  const hook: Segment = { from: hookTo - 0.5, to: hookTo, rate: 0.25, dim: true };
  const compareSegments: Segment[] | undefined = idea.compare && [
    hook,
    // Both sides finish together after ~14 s.
    { from: hookTo, to: a.win + 0.8, rate: (a.win + 0.8 - hookTo) / 14 },
  ];
  const segments: Segment[] = idea.segments ?? compareSegments ?? [
    hook,
    { from: hookTo, to: finaleFrom, rate: idea.speed },
    { from: finaleFrom, to: a.win - 0.1, rate: 0.7 },
    // Freeze on the finished shelf (before the win dialog) for the stamp.
    { from: a.win - 0.12, to: a.win - 0.07, rate: 0.03 },
  ];
  return {
    id: idea.id,
    clip: idea.clip,
    clipWidth: 1206,
    clipHeight: 2622,
    segments,
    pours: a.pours,
    seals: a.seals,
    win: a.win,
    spices: a.spices,
    level: a.level,
    hook: idea.hook,
    captions: idea.captions,
    stamp: idea.stamp ?? 'PERFECT!',
    music: idea.music,
    endCard: {
      line: 'Free on Google Play',
      cta: 'Link in bio 👆',
      tagline: idea.tagline ?? 'Sort the spices. Pack the jars. 🌶️',
    },
    endCardSeconds: 3.4,
    compare: idea.compare,
  };
}
