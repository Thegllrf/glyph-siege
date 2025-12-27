#!/usr/bin/env python3
"""Plays a siege twice with the same bot and seed: without a stop, and thrown away in every break and taken up again by a
new process from the file (game/last). Every line of both must be the same.

python3 -I tools/play_on.py GODOT [--rounds=N] [arguments of game/last/play_on.gd, such as --chassis=馬 --tier=2 --endless]
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEFT = 7
NOISE = re.compile(r'^(Godot Engine|OpenGL|Vulkan|\s*$)')


def play(godot, folder, words):
	run = subprocess.run([godot, '--headless', '--fixed-fps', '60', '--path', str(ROOT / 'game'), '-s', 'res://last/play_on.gd', '--',
		'--duration=480', f'--folder={folder}', *words], capture_output=True, text=True, encoding='utf-8')
	lines = [line for line in (run.stdout + run.stderr).splitlines() if not NOISE.match(line)]
	return run.returncode, lines


def main():
	godot, *words = sys.argv[1:]
	if not any(word.startswith('--bot=') for word in words):
		words.append('--bot=guard')
	with tempfile.TemporaryDirectory() as one, tempfile.TemporaryDirectory() as two:
		code, whole = play(godot, one, words)
		parts, times = [], 0
		again, lines = play(godot, two, [*words, '--leave'])
		parts += lines
		while again == LEFT:
			times += 1
			again, lines = play(godot, two, [*words, '--leave', '--again'])
			parts += lines
	for number, (left, right) in enumerate(zip(whole + [''] * len(parts), parts + [''] * len(whole))):
		if left != right:
			print(f'FAIL {" ".join(words)}: line {number + 1} after {times} new processes\n  whole  {left}\n  parts  {right}')
			break
	else:
		wrong = [line for line in whole if 'ERROR' in line or line.startswith('FAIL')]
		if not whole or code or again or wrong or not times:
			print(f'FAIL {" ".join(words)}: codes {code} {again}, {times} new processes', *(wrong or whole[-5:]), sep='\n  ')
			return 1
		print(f'same  {" ".join(words)}: {len(whole)} lines, {times} new processes')
		print('  ' + next((line for line in reversed(whole) if line.startswith('bot=')), whole[-1]))
		return 0
	return 1


sys.exit(main())
