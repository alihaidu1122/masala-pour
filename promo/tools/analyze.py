"""Finds pour, seal and win times in an autoplay recording.

Usage: python3 tools/analyze.py LEVEL clip.mov run.log
Prints JSON: {pours, seals, win, spices, moves, events}.
Pours come from motion in the jar area (tools/motion.swift); which pours
seal a jar comes from replaying the logged moves on the level's jars.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

level_id, clip, log = int(sys.argv[1]), sys.argv[2], sys.argv[3]
root = Path(__file__).resolve().parent.parent
levels = json.loads((root.parent / 'assets/levels/levels_001_300.json').read_text())['levels']
level = next(l for l in levels if l['id'] == level_id)
cap = level['capacity']
jars = [list(j) for j in level['jars']]
spices = len({c for j in jars for c in j})

moves = [tuple(map(int, m)) for m in re.findall(r'AUTOPLAY move (\d+)>(\d+)', Path(log).read_text())]

# Replay to find which moves seal a jar.
sealing = []
for i, (a, b) in enumerate(moves):
    while max(a, b) >= len(jars):
        jars.append([])
    src, dst = jars[a], jars[b]
    c = src[-1]
    run = 1
    while run < len(src) and src[-1 - run] == c:
        run += 1
    n = min(run, cap - len(dst))
    for _ in range(n):
        dst.append(src.pop())
    if len(dst) == cap and len(set(dst)) == 1:
        sealing.append(i)

out = subprocess.run(['swift', str(root / 'tools/motion.swift'), clip],
                     capture_output=True, text=True).stdout
lines = out.splitlines()
times = [float(x) for x in lines[0].split()]
peaks = [float(x) for x in lines[1].split()[1:]]
duration = float(lines[2].split()[1])

# The win dialog is the biggest burst of motion in the last part.
late = [i for i, t in enumerate(times) if t > duration * 0.5]
wi = max(late, key=lambda i: peaks[i])
win = times[wi]

# Pours: the game shows the win dialog 2.65 s after the last pour, so the
# last pour is the event nearest that; the pours are the N events up to it.
merged = []
for t in times[:wi]:
    if merged and t - merged[-1] < 0.45:
        continue
    merged.append(t)
n = len(moves)
end = min(range(len(merged)), key=lambda i: abs(merged[i] - (win - 2.65)))
pours = merged[max(0, end - n + 1):end + 1]
seals = [round(pours[i] + 0.6, 2) for i in sealing if i < len(pours)]
last_seal = seals[-1] if seals else pours[-1] + 0.6

print(json.dumps({
    'level': level_id,
    'moves': n,
    'spices': spices,
    'pours': pours,
    'seals': seals,
    'win': round(last_seal + 0.9, 2),
    'dialog': win,
    'events': times,
}))
