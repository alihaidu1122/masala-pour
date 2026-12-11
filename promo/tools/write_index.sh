#!/bin/bash
# Regenerates src/videos/data/index.ts from the JSON files beside it.
cd "$(dirname "$0")/../src/videos/data"
{
  for f in *.json; do n=${f%.json}; echo "import $n from './$f';"; done
  echo; echo -n "export default { "; for f in *.json; do echo -n "${f%.json}, "; done; echo "};"
} > index.ts
