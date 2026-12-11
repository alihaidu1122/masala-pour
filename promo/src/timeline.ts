import { VideoConfig, When } from './types';

export const FPS = 30;

export type Placed = {
  from: number;
  to: number;
  rate: number;
  dim?: boolean;
  clip?: number;
  /** Output start frame and length. */
  start: number;
  frames: number;
};

/** Lays the segments end to end on the output timeline. */
export function place(cfg: VideoConfig): Placed[] {
  let start = 0;
  return cfg.segments.map((s) => {
    const frames = Math.round(((s.to - s.from) / s.rate) * FPS);
    const p = { ...s, start, frames };
    start += frames;
    return p;
  });
}

export function gameplayFrames(cfg: VideoConfig): number {
  const p = place(cfg);
  const last = p[p.length - 1];
  return last.start + last.frames;
}

export function totalFrames(cfg: VideoConfig): number {
  return gameplayFrames(cfg) + Math.round(cfg.endCardSeconds * FPS);
}

/** Output frame for a source time, or null if that moment was cut. */
export function frameOf(cfg: VideoConfig, t: number, clip = 0): number | null {
  for (const s of place(cfg)) {
    if ((s.clip ?? 0) !== clip) continue;
    if (t >= s.from && t <= s.to) {
      return s.start + Math.round(((t - s.from) / s.rate) * FPS);
    }
  }
  return null;
}

/** Output frames for a list of source times (cut moments dropped). */
export function framesOf(cfg: VideoConfig, ts: number[], clip = 0): number[] {
  return ts.map((t) => frameOf(cfg, t, clip)).filter((f): f is number => f !== null);
}

/** Output frame for a caption's [When]. */
export function frameFor(cfg: VideoConfig, w: When): number {
  const p = place(cfg);
  if (typeof w === 'number') return Math.round(w * FPS);
  if (w === 'start') return p.length > 1 ? p[1].start : 0;
  if (w === 'final') return p[p.length - 1].start;
  if (w === 'win') return frameOf(cfg, cfg.win) ?? p[p.length - 1].start;
  if ('pour' in w) {
    const i = w.pour < 0 ? cfg.pours.length + w.pour : w.pour;
    return frameOf(cfg, cfg.pours[Math.max(0, Math.min(cfg.pours.length - 1, i))]) ?? 0;
  }
  const main = p.length > 2 ? p[1] : p[0];
  return Math.round(main.start + main.frames * w.frac);
}
