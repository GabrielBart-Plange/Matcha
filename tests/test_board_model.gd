extends SceneTree
## Headless logic test script for BoardModel and scoring rules.
## Run with: godot --headless --script res://tests/test_board_model.gd

const BoardModelScript = preload("res://scripts/board/board_model.gd")


func _init() -> void:
	var passed: int = 0
	var failed: int = 0

	# 1. Initial board has no matches and at least one valid move
	var bm = BoardModelScript.new(42)
	if bm.generate_playable_board() and bm.find_matches()["cells"].is_empty() and bm.find_first_valid_move().size() == 2:
		passed += 1
	else:
		printerr("FAIL: generate_playable_board did not produce a valid match-free board")
		failed += 1

	# 2. L-shape intersection deduplicates shared tile while keeping both runs
	for r in range(bm.ROWS):
		for c in range(bm.COLS):
			bm.grid[r][c] = (r * 3 + c) % 6
	# Force horizontal 3 at row 0 cols 0..2 and vertical 3 at col 0 rows 0..2
	bm.grid[0][0] = 0
	bm.grid[0][1] = 0
	bm.grid[0][2] = 0
	bm.grid[1][0] = 0
	bm.grid[2][0] = 0
	var res: Dictionary = bm.find_matches()
	if res["cells"].size() == 5 and res["runs"].size() == 2:
		passed += 1
	else:
		printerr("FAIL: L-shape match expected 5 unique cells and 2 runs, got %d cells / %d runs" % [res["cells"].size(), res["runs"].size()])
		failed += 1

	# 3. Cascade scoring math: 3 tiles x1 = 60, x2 = 120; 4 tiles x1 = 80+60 = 140
	var m3 := { "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], "runs": [{ "length": 3 }] }
	var m4 := { "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "runs": [{ "length": 4 }] }
	if bm.calculate_match_points(m3, 1) == 60 and bm.calculate_match_points(m3, 2) == 120 and bm.calculate_match_points(m4, 1) == 140:
		passed += 1
	else:
		printerr("FAIL: calculate_match_points mismatch")
		failed += 1

	# 4. Power-up cell coverage
	var row_cells: Array = bm.get_power_up_cells("row", Vector2i(3, 2))
	var col_cells: Array = bm.get_power_up_cells("col", Vector2i(3, 2))
	var bomb_cells: Array = bm.get_power_up_cells("bomb", Vector2i(3, 3))
	var hammer_cells: Array = bm.get_power_up_cells("hammer", Vector2i(3, 3))
	if row_cells.size() == 8 and col_cells.size() == 8 and bomb_cells.size() == 9 and hammer_cells.size() == 1:
		passed += 1
	else:
		printerr("FAIL: power-up coverage mismatch")
		failed += 1

	print("Matcha BoardModel tests complete: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
