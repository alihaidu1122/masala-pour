import React from 'react';
import {
  AbsoluteFill,
  Audio,
  Img,
  interpolate,
  OffthreadVideo,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from 'remotion';
import { Caption, Format, VideoConfig } from './types';
import { FPS, frameFor, frameOf, framesOf, gameplayFrames, place, Placed } from './timeline';

const FONT = '"Arial Rounded MT Bold", "Arial Rounded MT", "Avenir Next", system-ui, sans-serif';
const GOLD = '#FFC83D';
const PURPLE_DARK = '#2A0B45';
const SPICE = ['#FFB627', '#FF8C1A', '#E5483B', '#7BC05A', '#FF6FB5', '#FFD75E', '#4FC3F7', '#B388FF'];

/** Source rows shown in full-screen layouts (drops the status bar). */
const CROP_TOP = 180;
const CROP_H = 2144;

export type PromoProps = {
  cfg: VideoConfig;
  format: Format;
  music: boolean;
};

export const Promo: React.FC<PromoProps> = ({ cfg, format, music }) => {
  const gp = gameplayFrames(cfg);
  const placed = place(cfg);
  const pours = framesOf(cfg, cfg.pours);
  const seals = framesOf(cfg, cfg.seals);
  const lastSeg = placed[placed.length - 1];
  // The win lands on the final freeze frame when there is one.
  const win = lastSeg.rate < 0.1 ? lastSeg.start : frameOf(cfg, cfg.win);
  const finale = lastSeg.rate < 0.1 ? placed[placed.length - 2] : lastSeg;
  const cuts = placed.slice(1).map((p) => p.start);
  const vertical = format === 'vertical';
  const track = cfg.music === 'none' ? null : `music_${cfg.music}.wav`;

  return (
    <AbsoluteFill style={{ backgroundColor: PURPLE_DARK, fontFamily: FONT }}>
      <Sequence durationInFrames={gp}>
        {cfg.compare ? (
          <CompareStage cfg={cfg} vertical={vertical} />
        ) : (
          <GameStage cfg={cfg} vertical={vertical} seals={seals} win={win} />
        )}
        <Shade />
        {!cfg.compare && seals.map((s, i) => <SealBurst key={i} at={s} index={i} />)}
        {!cfg.compare && <SpeedBadge placed={placed} vertical={vertical} />}
        {cfg.captions.map((c, i) => (
          <CaptionPop key={i} c={c} cfg={cfg} vertical={vertical} />
        ))}
        {win !== null && <Stamp at={win + 2} text={cfg.stamp} />}
        <Hook cfg={cfg} vertical={vertical} />
        <CutFlash cuts={cuts} />
      </Sequence>

      <Sequence from={gp}>
        <EndCard cfg={cfg} vertical={vertical} />
      </Sequence>

      {/* ── Sound ── */}
      {music && track && (
        <Audio
          src={staticFile(track)}
          volume={(f) =>
            interpolate(f, [0, 8, finale.start, finale.start + 10, gp, gp + 70, gp + 100],
              [0, 0.34, 0.34, 0.2, 0.3, 0.3, 0], { extrapolateRight: 'clamp' })
          }
        />
      )}
      <Sequence from={0} durationInFrames={70}>
        <Audio src={staticFile('riser.wav')} volume={0.32} />
      </Sequence>
      {cuts.map((f, i) => (
        <Sequence key={`w${i}`} from={Math.max(0, f - 6)} durationInFrames={20}>
          <Audio src={staticFile('whoosh.wav')} volume={0.4} />
        </Sequence>
      ))}
      {pours.map((f, i) => (
        <Sequence key={`p${i}`} from={f + 6} durationInFrames={45}>
          <Audio src={staticFile('pour_spice.wav')} volume={0.6} />
        </Sequence>
      ))}
      {seals.map((f, i) => (
        <Sequence key={`s${i}`} from={f} durationInFrames={40}>
          <Audio src={staticFile('clink.wav')} volume={0.85} />
          <Audio src={staticFile('pop.wav')} volume={0.35} />
        </Sequence>
      ))}
      {cfg.captions.map((c, i) => (
        <Sequence key={`c${i}`} from={frameFor(cfg, c.at)} durationInFrames={10}>
          <Audio src={staticFile('pop.wav')} volume={0.22} />
        </Sequence>
      ))}
      {win !== null && (
        <>
          <Sequence from={win}>
            <Audio src={staticFile('win.mp3')} volume={0.85} />
          </Sequence>
          <Sequence from={win + 2} durationInFrames={40}>
            <Audio src={staticFile('ding.wav')} volume={0.45} />
          </Sequence>
        </>
      )}
      <Sequence from={gp}>
        <Audio src={staticFile('whoosh.wav')} volume={0.5} />
        <Audio src={staticFile('complete.mp3')} volume={0.6} />
      </Sequence>
    </AbsoluteFill>
  );
};

// ── Gameplay ─────────────────────────────────────────────────────────────

/** Full-screen gameplay with a slow push-in and zoom punches. */
const GameStage: React.FC<{
  cfg: VideoConfig;
  vertical: boolean;
  seals: number[];
  win: number | null;
}> = ({ cfg, vertical, seals, win }) => {
  const f = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const placed = place(cfg);
  const gp = gameplayFrames(cfg);

  // Camera: slow push-in, a punch on each sealed jar, a bigger one on win.
  let scale = interpolate(f, [0, gp], [1.0, 1.06]);
  for (const s of seals) {
    const d = f - s;
    if (d >= 0) scale += 0.05 * Math.exp(-(d * d) / 50) * Math.min(1, d / 2);
  }
  if (win !== null && f >= win) {
    scale += 0.07 * spring({ frame: f - win, fps, config: { damping: 10 } }) * Math.exp(-(f - win) / 45);
  }
  // Hook: zoom from close-up out to the board.
  const hook = placed[0];
  if (f < hook.frames) scale += interpolate(f, [0, hook.frames], [0.18, 0.04]);
  // Tiny shake on the win.
  const shake = win !== null && f >= win && f < win + 10 ? Math.sin(f * 2.3) * (10 - (f - win)) : 0;

  // Size of the gameplay picture.
  const s = vertical ? width / cfg.clipWidth : height / CROP_H;
  const vw = cfg.clipWidth * s;
  const vh = cfg.clipHeight * s;
  const left = (width - vw) / 2;
  const top = -CROP_TOP * s + (vertical ? (height - CROP_H * s) / 2 : 0);

  return (
    <AbsoluteFill>
      {!vertical && <Backdrop />}
      <AbsoluteFill
        style={{
          transform: `translate(${shake}px, ${shake * 0.6}px) scale(${scale})`,
          transformOrigin: `50% ${vertical ? 46 : 50}%`,
        }}
      >
        <div
          style={{
            position: 'absolute',
            left,
            top,
            width: vw,
            height: vh,
            ...(vertical ? {} : { borderRadius: 40, overflow: 'hidden', boxShadow: '0 0 0 8px #FFC83D' }),
          }}
        >
          {placed.map((p, i) => (
            <Clip key={i} p={p} src={cfg.clip} />
          ))}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

const Clip: React.FC<{ p: Placed; src: string }> = ({ p, src }) => (
  <Sequence from={p.start} durationInFrames={p.frames} layout="none">
    <OffthreadVideo
      src={staticFile(src)}
      trimBefore={Math.round(p.from * FPS)}
      trimAfter={Math.round(p.to * FPS) + 1}
      playbackRate={p.rate}
      muted
      style={{ position: 'absolute', inset: 0, width: '100%', height: '100%' }}
    />
    {p.dim && <DimOverlay frames={p.frames} />}
  </Sequence>
);

/** "Level A vs Level B": both recordings side by side, finishing together. */
const CompareStage: React.FC<{ cfg: VideoConfig; vertical: boolean }> = ({ cfg, vertical }) => {
  const f = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const c = cfg.compare!;
  const placed = place(cfg);
  const main = placed[1];
  const b = c.analysis;
  const bFrom = Math.max(0.5, b.pours[0] - 0.25);
  const bTo = b.win + 0.8;
  const bRate = (bTo - bFrom) / (main.frames / FPS);
  const colW = width / 2 - 18;
  const s = colW / cfg.clipWidth;
  const vh = cfg.clipHeight * s;
  const top = vertical ? 330 : 150;
  const vs = spring({ frame: f - main.start, fps, config: { damping: 8 } });
  const label = (text: string, x: number, color: string, delay: number) => (
    <div
      style={{
        position: 'absolute',
        left: x,
        width: colW,
        top: top - (vertical ? 120 : 100),
        textAlign: 'center',
        transform: `scale(${spring({ frame: f - delay, fps, config: { damping: 9 } })})`,
      }}
    >
      <span
        style={{
          display: 'inline-block',
          padding: '14px 30px',
          borderRadius: 40,
          background: color,
          color: 'white',
          fontSize: vertical ? 54 : 44,
          boxShadow: '0 8px 0 rgba(0,0,0,0.3)',
        }}
      >
        {text}
      </span>
    </div>
  );
  const panel = (x: number, children: React.ReactNode, color: string) => (
    <div
      style={{
        position: 'absolute',
        left: x,
        top,
        width: colW,
        height: Math.min(vh, height - top - 40),
        borderRadius: 34,
        overflow: 'hidden',
        boxShadow: `0 0 0 7px ${color}, 0 20px 50px rgba(0,0,0,0.5)`,
        background: '#000',
      }}
    >
      <div style={{ position: 'absolute', left: 0, top: -CROP_TOP * s * 0.6, width: colW, height: vh }}>
        {children}
      </div>
    </div>
  );
  return (
    <AbsoluteFill>
      <Backdrop />
      {panel(12, placed.map((p, i) => <Clip key={i} p={p} src={cfg.clip} />), '#7BC05A')}
      {panel(
        width / 2 + 6,
        <>
          <Sequence durationInFrames={main.start} layout="none">
            <OffthreadVideo
              src={staticFile(c.clip)}
              trimBefore={Math.round(Math.max(0, bFrom - 0.5) * FPS)}
              trimAfter={Math.round(bFrom * FPS) + 1}
              playbackRate={0.5 / (main.start / FPS)}
              muted
              style={{ position: 'absolute', inset: 0, width: '100%', height: '100%' }}
            />
            <DimOverlay frames={main.start} />
          </Sequence>
          <Sequence from={main.start} durationInFrames={main.frames} layout="none">
            <OffthreadVideo
              src={staticFile(c.clip)}
              trimBefore={Math.round(bFrom * FPS)}
              trimAfter={Math.round(bTo * FPS) + 1}
              playbackRate={bRate}
              muted
              style={{ position: 'absolute', inset: 0, width: '100%', height: '100%' }}
            />
          </Sequence>
        </>,
        '#E5483B',
      )}
      {label(c.labelA, 12, '#3FAE2E', main.start)}
      {label(c.labelB, width / 2 + 6, '#D63A2E', main.start + 6)}
      <div
        style={{
          position: 'absolute',
          left: width / 2 - 75,
          top: top + 380,
          width: 150,
          height: 150,
          borderRadius: 75,
          background: GOLD,
          border: `8px solid ${PURPLE_DARK}`,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          fontSize: 64,
          color: PURPLE_DARK,
          transform: `scale(${vs}) rotate(${Math.sin(f / 8) * 8}deg)`,
        }}
      >
        VS
      </div>

    </AbsoluteFill>
  );
};

const DimOverlay: React.FC<{ frames: number }> = ({ frames }) => {
  const f = useCurrentFrame();
  const o = interpolate(f, [0, frames - 6, frames], [0.6, 0.6, 0], { extrapolateRight: 'clamp' });
  return <AbsoluteFill style={{ background: 'black', opacity: o }} />;
};

/** Darker top and bottom so captions read well on any background. */
const Shade: React.FC = () => (
  <AbsoluteFill
    style={{
      background:
        'linear-gradient(rgba(20,5,35,0.75) 0%, rgba(20,5,35,0.0) 26%, rgba(20,5,35,0) 78%, rgba(20,5,35,0.55) 100%)',
    }}
  />
);

const CutFlash: React.FC<{ cuts: number[] }> = ({ cuts }) => {
  const f = useCurrentFrame();
  let o = 0;
  for (const c of cuts) {
    const d = f - c;
    if (d >= 0 && d < 7) o = Math.max(o, 1 - d / 7);
  }
  return <AbsoluteFill style={{ background: 'white', opacity: o * 0.45, pointerEvents: 'none' }} />;
};

// ── Background ───────────────────────────────────────────────────────────

const Backdrop: React.FC = () => {
  const f = useCurrentFrame();
  const { width, height } = useVideoConfig();
  return (
    <AbsoluteFill
      style={{ background: `radial-gradient(circle at 50% 35%, #6A2BA8 0%, #3A1066 45%, ${PURPLE_DARK} 100%)` }}
    >
      {Array.from({ length: 26 }, (_, i) => {
        const x = ((i * 137.5) % 100) / 100;
        const speed = 0.6 + ((i * 37) % 10) / 10;
        const y = (((i * 61) % 100) / 100 - (f * speed) / 900 + 2) % 1;
        const size = 10 + ((i * 13) % 18);
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: x * width,
              top: y * height,
              width: size,
              height: size,
              borderRadius: size,
              background: SPICE[i % SPICE.length],
              opacity: 0.22,
              transform: `rotate(${f * 2 + i * 40}deg) scaleX(1.6)`,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

// ── Effects ──────────────────────────────────────────────────────────────

/** Spice confetti and a "+1" when a jar is sealed. */
const SealBurst: React.FC<{ at: number; index: number }> = ({ at, index }) => {
  const f = useCurrentFrame();
  const { width, height } = useVideoConfig();
  const d = f - at;
  if (d < 0 || d > 40) return null;
  const cx = width / 2;
  const cy = height * 0.55;
  const pieces = Array.from({ length: 34 }, (_, i) => i);
  return (
    <AbsoluteFill style={{ pointerEvents: 'none' }}>
      {pieces.map((i) => {
        const ang = (i / pieces.length) * Math.PI * 2 + index;
        const v = 18 + ((i * 7) % 13);
        const x = cx + Math.cos(ang) * v * d;
        const y = cy + Math.sin(ang) * v * d * 0.8 + 0.9 * d * d;
        const size = 14 + ((i * 5) % 12);
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: x,
              top: y,
              width: size,
              height: size * 0.6,
              borderRadius: 4,
              background: SPICE[(i + index) % SPICE.length],
              opacity: interpolate(d, [0, 28, 40], [1, 1, 0]),
              transform: `rotate(${d * 25 + i * 30}deg)`,
            }}
          />
        );
      })}
      <div
        style={{
          position: 'absolute',
          left: 0,
          width,
          top: cy - 120 - d * 5,
          textAlign: 'center',
          fontSize: 92,
          color: GOLD,
          WebkitTextStroke: `12px ${PURPLE_DARK}`,
          paintOrder: 'stroke fill',
          opacity: interpolate(d, [0, 4, 26, 36], [0, 1, 1, 0]),
          transform: `scale(${interpolate(d, [0, 5, 9], [0.4, 1.25, 1], { extrapolateRight: 'clamp' })})`,
        }}
      >
        +1 🫙
      </div>
    </AbsoluteFill>
  );
};

/** Row of little jars that fill as spices are packed. */
const PackedRow: React.FC<{ cfg: VideoConfig; seals: number[]; vertical: boolean }> = ({
  cfg,
  seals,
  vertical,
}) => {
  const f = useCurrentFrame();
  const { fps, width } = useVideoConfig();
  const hook = place(cfg)[0];
  if (f < hook.frames) return null;
  const n = cfg.spices;
  const size = Math.min(56, (width * 0.6) / n);
  const enter = spring({ frame: f - hook.frames, fps, config: { damping: 12 } });
  return (
    <div
      style={{
        position: 'absolute',
        top: vertical ? 395 : 150,
        left: 0,
        width,
        display: 'flex',
        justifyContent: 'center',
        gap: 10,
        opacity: enter,
      }}
    >
      {Array.from({ length: n }, (_, i) => {
        const at = seals[i];
        const done = at !== undefined && f >= at;
        const pop = done ? spring({ frame: f - at, fps, config: { damping: 7 } }) : 0;
        return (
          <div
            key={i}
            style={{
              width: size,
              height: size * 1.2,
              borderRadius: size * 0.25,
              border: `4px solid ${done ? GOLD : 'rgba(255,255,255,0.5)'}`,
              background: done ? SPICE[i % SPICE.length] : 'rgba(42,11,69,0.6)',
              transform: `scale(${done ? 0.8 + pop * 0.2 + (1 - pop) * 0.4 : 0.85})`,
              boxShadow: done ? `0 0 18px ${GOLD}` : 'none',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              fontSize: size * 0.5,
              color: 'white',
            }}
          >
            {done ? '✓' : ''}
          </div>
        );
      })}
    </div>
  );
};

const SpeedBadge: React.FC<{ placed: Placed[]; vertical: boolean }> = ({ placed, vertical }) => {
  const f = useCurrentFrame();
  const seg = placed.find((p) => f >= p.start && f < p.start + p.frames);
  if (!seg || seg.dim || seg.rate < 0.1 || (seg.rate > 0.9 && seg.rate < 1.3)) return null;
  const local = f - seg.start;
  const text = seg.rate >= 1.3 ? `⏩ ${Math.round(seg.rate * 10) / 10}x` : '🐢 SLOW-MO';
  return (
    <div
      style={{
        position: 'absolute',
        left: 36,
        top: vertical ? 480 : 220,
        padding: '10px 22px',
        borderRadius: 30,
        background: seg.rate >= 1.3 ? 'rgba(42,11,69,0.85)' : '#E5483B',
        border: `3px solid ${GOLD}`,
        color: 'white',
        fontSize: 32,
        opacity: interpolate(local, [0, 6], [0, 1], { extrapolateRight: 'clamp' }),
      }}
    >
      {text}
    </div>
  );
};

const Stamp: React.FC<{ at: number; text: string }> = ({ at, text }) => {
  const f = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const d = f - at;
  if (d < 0) return null;
  const s = spring({ frame: d, fps, config: { damping: 7, stiffness: 140 } });
  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', pointerEvents: 'none' }}>
      <div
        style={{
          position: 'absolute',
          top: height * 0.3,
          width,
          textAlign: 'center',
          transform: `scale(${interpolate(s, [0, 1], [3, 1])}) rotate(-8deg)`,
          opacity: interpolate(d, [0, 3], [0, 1], { extrapolateRight: 'clamp' }),
        }}
      >
        <span
          style={{
            display: 'inline-block',
            padding: '18px 44px',
            borderRadius: 30,
            border: `10px solid ${GOLD}`,
            background: 'rgba(229,72,59,0.92)',
            color: 'white',
            fontSize: 110,
            letterSpacing: 4,
            boxShadow: '0 20px 60px rgba(0,0,0,0.5)',
            textShadow: '0 6px 0 rgba(0,0,0,0.3)',
          }}
        >
          {text}
        </span>
        <div style={{ fontSize: 90, marginTop: 10 }}>
          {['⭐', '⭐', '⭐'].map((st, i) => (
            <span
              key={i}
              style={{
                display: 'inline-block',
                transform: `scale(${spring({ frame: d - 6 - i * 4, fps, config: { damping: 6 } })})`,
              }}
            >
              {st}
            </span>
          ))}
        </div>
      </div>
    </AbsoluteFill>
  );
};

// ── Text ─────────────────────────────────────────────────────────────────

const strokeStyle = (size: number): React.CSSProperties => ({
  fontSize: size,
  color: 'white',
  WebkitTextStroke: `${Math.round(size * 0.15)}px ${PURPLE_DARK}`,
  paintOrder: 'stroke fill',
  textShadow: `0 ${size * 0.08}px 0 ${PURPLE_DARK}, 0 ${size * 0.12}px ${size * 0.25}px rgba(0,0,0,0.5)`,
  lineHeight: 1.12,
  textAlign: 'center',
  letterSpacing: 1,
});

/** Words pop in one after another. */
const Words: React.FC<{ text: string; gold?: string[]; start: number; step?: number }> = ({
  text,
  gold = [],
  start,
  step = 3,
}) => {
  const f = useCurrentFrame();
  const { fps } = useVideoConfig();
  return (
    <>
      {text.split(' ').map((w, i) => {
        const s = spring({ frame: f - start - i * step, fps, config: { damping: 9, stiffness: 200 } });
        return (
          <span
            key={i}
            style={{
              display: 'inline-block',
              color: gold.includes(w) ? GOLD : 'white',
              transform: `scale(${s}) translateY(${(1 - s) * 30}px)`,
              opacity: Math.min(1, s * 2),
              marginRight: '0.25em',
            }}
          >
            {w}
          </span>
        );
      })}
    </>
  );
};

const Hook: React.FC<{ cfg: VideoConfig; vertical: boolean }> = ({ cfg, vertical }) => {
  const f = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const first = place(cfg)[0];
  if (f > first.frames) return null;
  const out = interpolate(f, [first.frames - 6, first.frames], [1, 0], { extrapolateLeft: 'clamp' });
  const wobble = Math.sin(f / 4) * 1.5;
  const emoji = spring({ frame: f - 8, fps, config: { damping: 6 } });
  return (
    <AbsoluteFill style={{ alignItems: 'center', justifyContent: 'center', opacity: out }}>
      {cfg.hook.emoji && (
        <div
          style={{
            fontSize: 190,
            transform: `scale(${emoji}) rotate(${Math.sin(f / 3) * 10}deg)`,
            marginBottom: 10,
          }}
        >
          {cfg.hook.emoji}
        </div>
      )}
      <div
        style={{
          ...strokeStyle(vertical ? 120 : 96),
          width: width * 0.9,
          transform: `rotate(${-3 + wobble}deg)`,
          marginTop: cfg.hook.emoji ? 0 : -height * 0.06,
        }}
      >
        <Words text={cfg.hook.text} gold={cfg.hook.gold} start={0} step={4} />
      </div>
      {cfg.hook.sub && (
        <div
          style={{
            marginTop: 44,
            padding: '16px 36px',
            borderRadius: 60,
            background: 'rgba(42,11,69,0.88)',
            border: `4px solid ${GOLD}`,
            color: 'white',
            fontSize: vertical ? 46 : 38,
            opacity: interpolate(f, [16, 24], [0, 1], { extrapolateRight: 'clamp' }),
            transform: `translateY(${interpolate(f, [16, 24], [30, 0], { extrapolateRight: 'clamp' })}px)`,
          }}
        >
          {cfg.hook.sub}
        </div>
      )}
    </AbsoluteFill>
  );
};

const CaptionPop: React.FC<{ c: Caption; cfg: VideoConfig; vertical: boolean }> = ({ c, cfg, vertical }) => {
  const f = useCurrentFrame();
  const { width } = useVideoConfig();
  const start = frameFor(cfg, c.at);
  const end = start + Math.round(c.dur * FPS);
  if (f < start || f > end) return null;
  const local = f - start;
  const out = interpolate(f, [end - 6, end], [1, 0], { extrapolateLeft: 'clamp' });
  return (
    <div
      style={{
        position: 'absolute',
        top: vertical ? 150 : 24,
        left: 0,
        width,
        display: 'flex',
        justifyContent: 'center',
        opacity: out,
      }}
    >
      <div
        style={{
          ...strokeStyle(c.size ?? (vertical ? 80 : 66)),
          maxWidth: width * 0.92,
          transform: `rotate(${-2 + Math.sin(local / 6)}deg)`,
        }}
      >
        <Words text={c.text} gold={c.gold} start={start} step={3} />
      </div>
    </div>
  );
};

// ── End card ─────────────────────────────────────────────────────────────

const EndCard: React.FC<{ cfg: VideoConfig; vertical: boolean }> = ({ cfg, vertical }) => {
  const f = useCurrentFrame();
  const { fps, height } = useVideoConfig();
  const inS = spring({ frame: f, fps, config: { damping: 12 } });
  const logo = spring({ frame: f - 3, fps, config: { damping: 8 } });
  const icon = spring({ frame: f - 10, fps, config: { damping: 8 } });
  const btn = spring({ frame: f - 16, fps, config: { damping: 10 } });
  const bounce = Math.abs(Math.sin(f / 5)) * 14;
  const shine = interpolate((f % 40) / 40, [0, 1], [-120, 220]);
  return (
    <AbsoluteFill
      style={{
        alignItems: 'center',
        justifyContent: 'center',
        background: `radial-gradient(circle at 50% 40%, #7A35BE 0%, #3A1066 55%, ${PURPLE_DARK} 100%)`,
        opacity: inS,
      }}
    >
      <Burst />
      <Confetti />
      <Img
        src={staticFile('app_logo.png')}
        style={{
          width: vertical ? 720 : 560,
          transform: `scale(${logo}) rotate(${Math.sin(f / 10) * 2}deg)`,
          filter: 'drop-shadow(0 20px 40px rgba(0,0,0,0.45))',
        }}
      />
      <div style={{ ...strokeStyle(vertical ? 60 : 46), marginTop: vertical ? 20 : 6, transform: `scale(${icon})` }}>
        {cfg.endCard.tagline}
      </div>
      <div
        style={{
          display: 'flex',
          gap: 18,
          marginTop: vertical ? 34 : 18,
          transform: `scale(${icon})`,
        }}
      >
        {['300+ levels', 'Daily rewards', 'Free'].map((t) => (
          <span
            key={t}
            style={{
              padding: '10px 22px',
              borderRadius: 30,
              background: 'rgba(42,11,69,0.8)',
              border: `3px solid ${GOLD}`,
              color: 'white',
              fontSize: vertical ? 34 : 28,
            }}
          >
            {t}
          </span>
        ))}
      </div>
      <div
        style={{
          marginTop: vertical ? 54 : 26,
          position: 'relative',
          overflow: 'hidden',
          padding: '28px 54px 28px 34px',
          borderRadius: 80,
          background: 'linear-gradient(#7BE061, #3FAE2E)',
          boxShadow: '0 12px 0 #2B7A20, 0 24px 40px rgba(0,0,0,0.4)',
          color: 'white',
          fontSize: vertical ? 60 : 48,
          display: 'flex',
          alignItems: 'center',
          gap: 22,
          transform: `scale(${btn * (1 + Math.sin(f / 4) * 0.02)})`,
          textShadow: '0 4px 0 #2B7A20',
        }}
      >
        <Img
          src={staticFile('app_icon.png')}
          style={{ width: vertical ? 92 : 74, height: vertical ? 92 : 74, borderRadius: 22, border: '4px solid white' }}
        />
        {cfg.endCard.line}
        <div
          style={{
            position: 'absolute',
            top: 0,
            left: `${shine}%`,
            width: '30%',
            height: '100%',
            background: 'linear-gradient(90deg, transparent, rgba(255,255,255,0.45), transparent)',
            transform: 'skewX(-20deg)',
          }}
        />
      </div>
      <div
        style={{
          ...strokeStyle(vertical ? 56 : 44),
          color: GOLD,
          marginTop: vertical ? 60 : 26,
          transform: `translateY(${-bounce}px) scale(${btn})`,
        }}
      >
        {cfg.endCard.cta}
      </div>
      {vertical && <div style={{ height: height * 0.1 }} />}
    </AbsoluteFill>
  );
};

const Confetti: React.FC = () => {
  const f = useCurrentFrame();
  const { width, height } = useVideoConfig();
  return (
    <AbsoluteFill style={{ pointerEvents: 'none' }}>
      {Array.from({ length: 40 }, (_, i) => {
        const x = ((i * 97) % 100) / 100;
        const y = -0.1 + ((f * (0.006 + (i % 5) * 0.002) + (i * 0.37) % 1) % 1.2);
        return (
          <div
            key={i}
            style={{
              position: 'absolute',
              left: x * width + Math.sin(f / 9 + i) * 30,
              top: y * height,
              width: 16,
              height: 10,
              borderRadius: 3,
              background: SPICE[i % SPICE.length],
              transform: `rotate(${f * 8 + i * 40}deg)`,
              opacity: 0.9,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

const Burst: React.FC = () => {
  const f = useCurrentFrame();
  const { width, height } = useVideoConfig();
  return (
    <AbsoluteFill style={{ opacity: 0.18 }}>
      <div style={{ position: 'absolute', left: width / 2, top: height * 0.4, transform: `rotate(${f * 0.6}deg)` }}>
        {Array.from({ length: 16 }, (_, i) => (
          <div
            key={i}
            style={{
              position: 'absolute',
              width: 0,
              height: 0,
              borderLeft: '70px solid transparent',
              borderRight: '70px solid transparent',
              borderBottom: `${Math.max(width, height)}px solid ${GOLD}`,
              transformOrigin: '50% 100%',
              transform: `translate(-50%, -100%) rotate(${i * 22.5}deg)`,
            }}
          />
        ))}
      </div>
    </AbsoluteFill>
  );
};
