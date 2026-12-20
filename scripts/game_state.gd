extends Node

const TOTAL_STAGES := 30
const SAVE_PATH := "user://bubble_shooter_save.cfg"

var current_stage: int = 1
var unlocked_stage: int = 1
var high_scores: Dictionary = {}
var muted: bool = false
var ads_consent: int = -1 # -1 not asked, 0 non-personalised, 1 personalised
var ads_age: int = -1 # -1 not asked, 0 under 13, 1 13 or older (COPPA)

func _ready() -> void:
	load_progress()

func unlock_next_stage(stage_num: int, score: int) -> void:
	var prev_best: int = high_scores.get(stage_num, 0)
	if score > prev_best:
		high_scores[stage_num] = score
	if stage_num >= unlocked_stage and stage_num < TOTAL_STAGES:
		unlocked_stage = stage_num + 1
	save_progress()

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_stage", unlocked_stage)
	cfg.set_value("progress", "high_scores", high_scores)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("ads", "consent", ads_consent)
	cfg.set_value("ads", "age", ads_age)
	cfg.save(SAVE_PATH)

func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		unlocked_stage = cfg.get_value("progress", "unlocked_stage", 1)
		high_scores = cfg.get_value("progress", "high_scores", {})
		muted = cfg.get_value("audio", "muted", false)
		ads_consent = cfg.get_value("ads", "consent", -1)
		ads_age = cfg.get_value("ads", "age", -1)
