#!/bin/bash
# Renders every video: vertical first (for review), then the other versions.
cd "$(dirname "$0")/.."
IDS=$(npx remotion compositions src/index.ts 2>/dev/null | grep -oE "^v[0-9a-z-]+-vertical " | sed 's/-vertical //')
for kind in vertical vertical-nomusic feed; do
  for id in $IDS; do
    n=${id%%-*}
    case $kind in
      vertical) out=out/${n}_vertical.mp4 ;;
      vertical-nomusic) out=out/${n}_vertical_nomusic.mp4 ;;
      feed) out=out/${n}_feed_4x5.mp4 ;;
    esac
    npx remotion render src/index.ts $id-$kind $out --codec=h264 --crf=18 --log=error && echo "done $out"
  done
done
