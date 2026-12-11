import React from 'react';
import { Composition } from 'remotion';
import { Promo, PromoProps } from './Promo';
import { FPS, totalFrames } from './timeline';
import { videos } from './videos/ideas';

export const Root: React.FC = () => (
  <>
    {videos.map((cfg) => (
      <React.Fragment key={cfg.id}>
        {/* TikTok, Reels, Shorts, Facebook Reels, Snapchat */}
        <Composition
          id={`${cfg.id}-vertical`}
          component={Promo as React.FC<PromoProps>}
          width={1080}
          height={1920}
          fps={FPS}
          durationInFrames={totalFrames(cfg)}
          defaultProps={{ cfg, format: 'vertical', music: true }}
        />
        {/* Same, without music: add a trending sound inside the app */}
        <Composition
          id={`${cfg.id}-vertical-nomusic`}
          component={Promo as React.FC<PromoProps>}
          width={1080}
          height={1920}
          fps={FPS}
          durationInFrames={totalFrames(cfg)}
          defaultProps={{ cfg, format: 'vertical', music: false }}
        />
        {/* Instagram / Facebook feed, X */}
        <Composition
          id={`${cfg.id}-feed`}
          component={Promo as React.FC<PromoProps>}
          width={1080}
          height={1350}
          fps={FPS}
          durationInFrames={totalFrames(cfg)}
          defaultProps={{ cfg, format: 'feed', music: true }}
        />
      </React.Fragment>
    ))}
  </>
);
