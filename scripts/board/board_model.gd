class_name BoardModel
extends RefCounted
## Pure match-3 grid model, decoupled from visuals and tweens.
## Grid coordinates are Vector2i(col, row) where col in [0, COLS), row in [0, ROWS).

const COLS: int = 8
const ROWS: int = 8
const NUM_TYPES: int = 6
const EMPTY: int = -1

const POINTS_PER_TILE: int = 20
const BONUS_RUN_4: int = 60
const BONUS_RUN_5_PLUS: int = 200
const POWER_UP_POINTS_PER_TILE: int = 10

const POWER_UPS := {
	"hammer": { "name": "Hammer", "cost": 100, "needs_target": true, "hint": "Click a tile to remove it" },
	"shuffle": { "name": "Shuffle", "cost": 150, "needs_target": false, "hint": "Rearranging the board..." },
	"row": { "name": "Row", "cost": 350, "needs_target": true, "hint": "Click any tile to clear its row" },
	"col": { "name": "Column", "cost": 350, "needs_target": true, "hint": "Click any tile to clear its column" },
	"bomb": { "name": "Bomb", "cost": 450, "needs_target": true, "hint": "Click a tile to blast a 3x3 area" },
	"rainbow": { "name": "Rainbow", "cost": 700, "needs_target": true, "hint": "Click a tile to clear its colour" },
}

## grid[row][col] stores tile type (0..NUM_TYPES-1) or EMPTY (-1)
var grid: Array = []
var rng := RandomNumberGenerator.new()


func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_allocate_empty_grid()


func _allocate_empty_grid() -> void:
	grid.clear()
	for r in range(ROWS):
		var row_arr: Array[int] = []
		row_arr.resize(COLS)
		row_arr.fill(EMPTY)
		grid.append(row_arr)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return in_bounds(a) and in_bounds(b) and (abs(a.x - b.x) + abs(a.y - b.y) == 1)


func get_tile(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return EMPTY
	return grid[cell.y][cell.x]


func set_tile(cell: Vector2i, tile_type: int) -> void:
	if in_bounds(cell):
		grid[cell.y][cell.x] = tile_type


func swap_cells(a: Vector2i, b: Vector2i) -> void:
	var tmp: int = grid[a.y][a.x]
	grid[a.y][a.x] = grid[b.y][b.x]
	grid[b.y][b.x] = tmp


func generate_playable_board(max_attempts: int = 20) -> bool:
	for _attempt in range(max_attempts):
		for r in range(ROWS):
			for c in range(COLS):
				grid[r][c] = _pick_non_matching_type(r, c)
		if find_first_valid_move().size() == 2:
			return true
	return false


func _pick_non_matching_type(r: int, c: int) -> int:
	var forbidden: Array[int] = []
	if c >= 2 and grid[r][c - 1] == grid[r][c - 2] and grid[r][c - 1] != EMPTY:
		forbidden.append(grid[r][c - 1])
	if r >= 2 and grid[r - 1][c] == grid[r - 2][c] and grid[r - 1][c] != EMPTY:
		forbidden.append(grid[r - 1][c])

	var choices: Array[int] = []
	for t in range(NUM_TYPES):
		if not forbidden.has(t):
			choices.append(t)
	if choices.is_empty():
		return rng.randi_range(0, NUM_TYPES - 1)
	return choices[rng.randi_range(0, choices.size() - 1)]


## Scans rows and columns for 3+ identical consecutive tiles.
## Overlapping L/T/cross intersections are deduplicated in "cells" while all runs
## are recorded in "runs" so bonus scoring applies cleanly.
func find_matches() -> Dictionary:
	var cell_set: Dictionary = {}
	var runs: Array[Dictionary] = []

	# Horizontal runs
	for r in range(ROWS):
		var c: int = 0
		while c < COLS:
			var t: int = grid[r][c]
			if t == EMPTY:
				c += 1
				continue
			var end_c: int = c + 1
			while end_c < COLS and grid[r][end_c] == t:
				end_c += 1
			var run_len: int = end_c - c
			if run_len >= 3:
				runs.append({ "type": t, "length": run_len, "horizontal": true })
				for k in range(c, end_c):
					cell_set[Vector2i(k, r)] = true
			c = end_c

	# Vertical runs
	for c in range(COLS):
		var r: int = 0
		while r < ROWS:
			var t: int = grid[r][c]
			if t == EMPTY:
				r += 1
				continue
			var end_r: int = r + 1
			while end_r < ROWS and grid[end_r][c] == t:
				end_r += 1
			var run_len: int = end_r - r
			if run_len >= 3:
				runs.append({ "type": t, "length": run_len, "horizontal": false })
				for k in range(r, end_r):
					cell_set[Vector2i(c, k)] = true
			r = end_r

	var cells: Array[Vector2i] = []
	for key in cell_set.keys():
		cells.append(key)

	return { "cells": cells, "runs": runs }


static func calculate_match_points(match_result: Dictionary, cascade_step: int) -> int:
	var cells: Array = match_result.get("cells", [])
	var runs: Array = match_result.get("runs", [])
	if cells.is_empty():
		return 0

	var base: int = cells.size() * POINTS_PER_TILE
	var bonus: int = 0
	for run in runs:
		var length: int = int(run.get("length", 3))
		if length == 4:
			bonus += BONUS_RUN_4
		elif length >= 5:
			bonus += BONUS_RUN_5_PLUS

	var mult: int = max(1, cascade_step)
	return (base + bonus) * mult


func clear_cells(cells: Array) -> void:
	for cell in cells:
		if in_bounds(cell):
			grid[cell.y][cell.x] = EMPTY


## Drops remaining tiles downward and spawns new tiles at the top.
## Returns an Array of move dicts for animation:
## { "from": Vector2i, "to": Vector2i, "type": int, "is_new": bool }
func apply_gravity_and_refill() -> Array[Dictionary]:
	var moves: Array[Dictionary] = []

	for c in range(COLS):
		var write_r: int = ROWS - 1
		# Move existing tiles down
		for read_r in range(ROWS - 1, -1, -1):
			var t: int = grid[read_r][c]
			if t != EMPTY:
				if write_r != read_r:
					grid[write_r][c] = t
					grid[read_r][c] = EMPTY
					moves.append({
						"from": Vector2i(c, read_r),
						"to": Vector2i(c, write_r),
						"type": t,
						"is_new": false,
					})
				write_r -= 1

		# Spawn new tiles above row 0 for remaining empty slots
		var spawn_index: int = 0
		for fill_r in range(write_r, -1, -1):
			spawn_index += 1
			var new_type: int = rng.randi_range(0, NUM_TYPES - 1)
			grid[fill_r][c] = new_type
			moves.append({
				"from": Vector2i(c, -spawn_index),
				"to": Vector2i(c, fill_r),
				"type": new_type,
				"is_new": true,
			})

	return moves


## Returns [cell_a, cell_b] for the first legal swap found, or [] if deadlocked.
func find_first_valid_move() -> Array[Vector2i]:
	for r in range(ROWS):
		for c in range(COLS):
			var a := Vector2i(c, r)
			if grid[r][c] == EMPTY:
				continue
			# Try right neighbour
			if c + 1 < COLS and grid[r][c + 1] != EMPTY and grid[r][c + 1] != grid[r][c]:
				var b := Vector2i(c + 1, r)
				swap_cells(a, b)
				var has_match: bool = not find_matches()["cells"].is_empty()
				swap_cells(a, b)
				if has_match:
					return [a, b]
			# Try bottom neighbour
			if r + 1 < ROWS and grid[r + 1][c] != EMPTY and grid[r + 1][c] != grid[r][c]:
				var b := Vector2i(c, r + 1)
				swap_cells(a, b)
				var has_match: bool = not find_matches()["cells"].is_empty()
				swap_cells(a, b)
				if has_match:
					return [a, b]
	return []


## Attempts to shuffle existing tiles into a board with no pre-existing matches
## and at least one valid move. Restores the original grid if all attempts fail.
func try_shuffle_playable(max_attempts: int = 12) -> bool:
	var original: Array[int] = []
	for r in range(ROWS):
		for c in range(COLS):
			original.append(grid[r][c])

	var bag: Array[int] = original.duplicate()
	for _attempt in range(max_attempts):
		# Fisher-Yates shuffle
		for i in range(bag.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: int = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp

		var idx: int = 0
		for r in range(ROWS):
			for c in range(COLS):
				grid[r][c] = bag[idx]
				idx += 1

		if find_matches()["cells"].is_empty() and find_first_valid_move().size() == 2:
			return true

	# Restore original grid if no playable shuffle was found
	var restore_idx: int = 0
	for r in range(ROWS):
		for c in range(COLS):
			grid[r][c] = original[restore_idx]
			restore_idx += 1
	return false


## Returns unique cells affected by a targeted power-up.
func get_power_up_cells(power_up_id: String, target: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not in_bounds(target):
		return cells

	match power_up_id:
		"hammer":
			if get_tile(target) != EMPTY:
				cells.append(target)
		"row":
			for c in range(COLS):
				var p := Vector2i(c, target.y)
				if get_tile(p) != EMPTY:
					cells.append(p)
		"col":
			for r in range(ROWS):
				var p := Vector2i(target.x, r)
				if get_tile(p) != EMPTY:
					cells.append(p)
		"bomb":
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					var p := Vector2i(target.x + dc, target.y + dr)
					if in_bounds(p) and get_tile(p) != EMPTY:
						cells.append(p)
		"rainbow":
			var target_type: int = get_tile(target)
			if target_type != EMPTY:
				for r in range(ROWS):
					for c in range(COLS):
						if grid[r][c] == target_type:
							cells.append(Vector2i(c, r))
	return cells
