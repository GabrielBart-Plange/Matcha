extends Node
## Manages Matcha's single-currency economy (POINTS only, zero coins).
## Session score and spendable points are intentionally kept separate so
## purchasing power-ups never reduces session_score or best_score.

signal economy_changed(session_score: int, spendable_points: int, best_score: int, score_delta: int, points_delta: int)

const SAVE_PATH := "user://matcha_save.cfg"
const SAVE_SECTION := "stats"
const SAVE_KEY_BEST := "best_score"

var session_score: int = 0
var spendable_points: int = 0
var best_score: int = 0


func _ready() -> void:
	load_best_score()


func earn(amount: int) -> void:
	if amount <= 0:
		return
	session_score += amount
	spendable_points += amount
	if session_score > best_score:
		best_score = session_score
		save_best_score()
	economy_changed.emit(session_score, spendable_points, best_score, amount, amount)


func can_afford(cost: int) -> bool:
	return cost >= 0 and spendable_points >= cost


func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	if cost == 0:
		return true
	spendable_points -= cost
	# Intentionally do NOT modify session_score or best_score.
	economy_changed.emit(session_score, spendable_points, best_score, 0, -cost)
	return true


func reset_session() -> void:
	var old_score := session_score
	var old_points := spendable_points
	session_score = 0
	spendable_points = 0
	economy_changed.emit(session_score, spendable_points, best_score, -old_score, -old_points)


func reset_all_progress() -> void:
	var old_score := session_score
	var old_points := spendable_points
	session_score = 0
	spendable_points = 0
	best_score = 0
	save_best_score()
	economy_changed.emit(session_score, spendable_points, best_score, -old_score, -old_points)


func save_best_score() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SAVE_SECTION, SAVE_KEY_BEST, best_score)
	cfg.save(SAVE_PATH)


func load_best_score() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err == OK:
		best_score = int(cfg.get_value(SAVE_SECTION, SAVE_KEY_BEST, 0))
