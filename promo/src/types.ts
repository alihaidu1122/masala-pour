/** One cut of the raw recording, in source seconds. */
export type Segment = {
  from: number;
  to: number;
  /** Playback speed (1 = real time). */
  rate: number;
  /** Darken the gameplay (for the hook text). */
  dim?: boolean;
  /** Which recording (0 = clip, 1 = clipB in compare videos). */
  clip?: number;
};

/** When a caption appears: output seconds, or a moment in the video. */
export type When =
  | number
  | 'start' // first pour
  | 'final' // start of the slow-motion finale
  | 'win'
  | { pour: number } // the n-th pour (negative counts from the end)
  | { frac: number }; // fraction of the fast gameplay part

export type Caption = {
  at: When;
  dur: number;
  text: string;
  /** Words to colour gold. */
  gold?: string[];
  size?: number;
};

export type Analysis = {
  level: number;
  moves: number;
  spices: number;
  pours: number[];
  seals: number[];
  win: number;
};

export type Music = 'bazaar' | 'chill' | 'hype' | 'none';

export type VideoConfig = {
  id: string;
  clip: string;
  clipWidth: number;
  clipHeight: number;
  segments: Segment[];
  /** Source times (s) of each pour. */
  pours: number[];
  /** Source times (s) when a jar is sealed. */
  seals: number[];
  win: number;
  spices: number;
  level: number;
  hook: { text: string; gold?: string[]; sub?: string; emoji?: string };
  captions: Caption[];
  stamp: string;
  music: Music;
  endCard: { line: string; cta: string; tagline: string };
  endCardSeconds: number;
  /** Second recording for side-by-side "vs" videos. */
  compare?: {
    clip: string;
    analysis: Analysis;
    labelA: string;
    labelB: string;
  };
};

export type Format = 'vertical' | 'feed';
