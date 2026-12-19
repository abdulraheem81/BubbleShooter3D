class_name StageData
extends RefCounted

# Returns a dictionary describing a stage (1..30):
# - stage: int
# - name: String
# - colors: int (3..6)
# - rows: int (4..10)
# - cols: int (9)
# - shots_before_drop: int (how many shots before ceiling drops 1 row)
# - pattern: String ("solid", "checker", "diamond", "arch", "stripes", "pyramid", "fortress", "chaos")
# - grid: Array of Array[int] (-1 = empty, 0..colors-1 = bubble color)

static func get_stage(stage_num: int) -> Dictionary:
	var s := clampi(stage_num, 1, 30)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + s * 7919

	var colors := 3
	if s >= 4:
		colors = 4
	if s >= 10:
		colors = 5
	if s >= 20:
		colors = 6

	var rows := clampi(4 + int(s / 4.0), 4, 10)
	var cols := 9
	var shots_before_drop := maxi(4, 10 - int(s / 5.0))

	var patterns := [
		"solid", "checker", "diamond", "arch",
		"stripes", "pyramid", "fortress", "chaos"
	]
	var pattern: String = patterns[(s - 1) % patterns.size()]
	var stage_names := [
		"First Pop", "Neon Steps", "Prism Gate", "Ruby Arch", "Azure Wave",
		"Emerald Core", "Solar Flare", "Crystal Maze", "Violet Storm", "Starlight",
		"Cyber Grid", "Orbit Shift", "Laser Pulse", "Nova Ring", "Quantum Leap",
		"Plasma Wall", "Nebula Drift", "Astro Fort", "Comet Tail", "Hyperion",
		"Eclipse", "Vortex", "Supernova", "Singularity", "Titan Gate",
		"Omega Loop", "Infinity", "Starforge", "Apex", "Grand Finale"
	]

	var grid: Array = []
	for r in range(rows):
		var row_arr: Array = []
		var row_cols := cols - (r % 2)
		for c in range(row_cols):
			var place := _should_place(pattern, r, c, rows, row_cols, rng)
			if place:
				var col_idx := _pick_color(pattern, r, c, colors, rng)
				row_arr.append(col_idx)
			else:
				row_arr.append(-1)
		grid.append(row_arr)

	return {
		"stage": s,
		"name": stage_names[s - 1],
		"colors": colors,
		"rows": rows,
		"cols": cols,
		"shots_before_drop": shots_before_drop,
		"pattern": pattern,
		"grid": grid,
	}

static func _should_place(pattern: String, r: int, c: int, rows: int, row_cols: int, rng: RandomNumberGenerator) -> bool:
	var mid := (row_cols - 1) * 0.5
	match pattern:
		"solid":
			return true
		"checker":
			return (r + c) % 2 == 0 or r < 2
		"diamond":
			var dist := absf(c - mid) + absf(r - rows * 0.4)
			return dist <= rows * 0.65
		"arch":
			if r < 2:
				return true
			return c <= 1 or c >= row_cols - 2
		"stripes":
			return r % 2 == 0 or c % 2 == 1
		"pyramid":
			var margin := int((rows - 1 - r) * 0.4)
			return c >= margin and c < row_cols - margin
		"fortress":
			return r == 0 or r == rows - 1 or c == 0 or c == row_cols - 1 or (r % 2 == 0 and c % 2 == 0)
		"chaos":
			return rng.randf() > 0.22
	return true

static func _pick_color(pattern: String, r: int, c: int, colors: int, rng: RandomNumberGenerator) -> int:
	match pattern:
		"stripes":
			return r % colors
		"checker":
			return (r + c) % colors
		"arch":
			return (r / 2) % colors
		_:
			return rng.randi_range(0, colors - 1)
