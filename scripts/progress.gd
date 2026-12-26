class_name ReutineProgress
extends RefCounted

const PuzzleRules = preload("res://scripts/puzzle_rules.gd")

const SAVE_PATH = "user://chapter_one.json"
const BACKUP_PATH = "user://chapter_one.backup.json"
const DATE = "17 октября"
var knowledge: Dictionary = {}
var canonical: Dictionary = {"coffee": false, "drawing": false, "project": false, "contact": false}
var trial: Dictionary = {}
var visited: Dictionary = {}
var seen_objects: Dictionary = {}
var hero: String = "alex"
var episode: String = "alex_room"
var dream: String = "routine"
var running: bool = false
var replay: bool = false
var minigame_success: bool = false
var current_screen: String = "location"
var game_archive: Dictionary = {}
var game_data: Dictionary = {}
var save_error: String = ""
var sound_enabled: bool = true
var storage_path: String = SAVE_PATH
var backup_path: String = BACKUP_PATH

func knows(key: String) -> bool:
	return bool(knowledge.get(key, false))

func learn(key: String) -> void:
	knowledge[key] = true

func event(key: String) -> bool:
	return bool(trial.get(key, canonical.get(key, false)))

func begin(who: String, start: String, selected_dream: String = "routine") -> void:
	replay = knows(who+"_day")
	hero = who
	episode = start
	dream = selected_dream
	trial = canonical.duplicate(true)
	running = true
	minigame_success = false
	current_screen = "location"
	game_data = {}
	game_archive = {}
	if who == "alex" and start == "alex_room":
		trial["coffee"] = false
		trial["drawing"] = false
		trial["project"] = false
	if who == "mia" and start == "mia_room":
		trial["drawing"] = false
		trial["project"] = false
	if who == "sam":
		trial["contact"] = false
	normalize(trial)

func normalize(events: Dictionary) -> void:
	if not events.get("coffee", false):
		events["drawing"] = false
	if not events.get("drawing", false):
		events["project"] = false
	if not events.get("project", false):
		events["contact"] = false

func changes() -> Array[String]:
	var result: Array[String] = []
	for key in canonical:
		if bool(trial.get(key, false)) != bool(canonical[key]):
			result.append(key)
	return result

func finish(accept: bool) -> void:
	if accept or not replay:
		canonical = trial.duplicate(true)
		normalize(canonical)
	trial.clear()
	running = false
	current_screen = "astral"
	game_data = {}

func pack() -> Dictionary:
	if not game_data.is_empty(): game_archive[episode] = game_data.duplicate(true)
	return {"version": 1, "knowledge": knowledge, "canonical": canonical, "trial": trial,
		"visited": visited, "seen_objects": seen_objects, "hero": hero, "episode": episode,
		"dream": dream, "running": running, "replay": replay, "minigame_success": minigame_success,
		"current_screen": current_screen, "game_data": game_data, "game_archive":game_archive, "sound_enabled": sound_enabled}

func save_game() -> bool:
	save_error = ""
	var temporary = storage_path + ".tmp"
	var file = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		save_error = "Не удалось открыть файл сохранения."
		return false
	file.store_string(JSON.stringify(pack(), "\t"))
	file.flush()
	file.close()
	if FileAccess.file_exists(storage_path):
		DirAccess.copy_absolute(storage_path, backup_path)
	var err = DirAccess.rename_absolute(temporary, storage_path)
	if err != OK:
		save_error = "Не удалось заменить сохранение: %s" % err
		return false
	return true

func load_game() -> bool:
	for path in [storage_path, backup_path]:
		if not FileAccess.file_exists(path):
			continue
		var parser = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) != OK:
			continue
		var parsed = restore_numbers(parser.data)
		if valid_save(parsed):
			apply_save(parsed)
			return true
	return false

func restore_numbers(value: Variant) -> Variant:
	# JSON has one numeric type; grid coordinates must regain integer identity.
	if value is float and is_finite(value) and value == floor(value) and absf(value)<2147483647:
		return int(value)
	if value is Array:
		var result: Array = []
		for element in value:
			result.append(restore_numbers(element))
		return result
	if value is Dictionary:
		var result: Dictionary = {}
		for key in value:
			result[key] = restore_numbers(value[key])
		return result
	return value

func valid_save(value: Variant) -> bool:
	if not value is Dictionary or value.get("version") != 1:
		return false
	for key in ["knowledge", "canonical", "trial", "visited", "seen_objects", "game_data"]:
		if not value.get(key) is Dictionary:
			return false
	for key in ["coffee", "drawing", "project", "contact"]:
		if not value.canonical.get(key) is bool:
			return false
	for key in ["hero", "episode", "dream", "current_screen"]:
		if not value.get(key) is String:
			return false
	for key in ["running", "minigame_success"]:
		if not value.get(key) is bool:
			return false
	for map_key in ["knowledge", "canonical", "trial", "visited", "seen_objects"]:
		for flag in value[map_key].values():
			if not flag is bool:
				return false
	if value.running:
		for key in ["coffee", "drawing", "project", "contact"]:
			if not value.trial.get(key) is bool:
				return false
	if value.current_screen == "minigame":
		var data: Dictionary = value.game_data
		if data.get("layout") == 2:
			if not PuzzleRules.valid(data):
				return false
		elif not valid_legacy_game(data):
			return false
	return value.hero in ["alex", "mia", "sam"] and value.dream in ["routine", "coffee", "courage", "listen"] and value.current_screen in ["location", "astral", "dream", "minigame", "outcome", "ending"]

func valid_legacy_game(data: Dictionary) -> bool:
		if not data.get("kind") in ["packing", "documents", "coffee", "parcels"]:
			return false
		if data.kind == "packing":
			if not data.get("picked") is Array or not (data.get("remaining") is float or data.get("remaining") is int):
				return false
			if data.remaining < 0 or data.remaining > 35 or data.picked.size() > 3:
				return false
			for item in data.picked:
				if not item in ["Ключи", "Пропуск", "Зарядка"] or data.picked.count(item) != 1:
					return false
		else:
			if not (data.get("step") is float or data.get("step") is int):
				return false
			if data.step < 0 or data.step > (4 if data.kind == "documents" else 3) or data.step != floor(data.step):
				return false
		return true

func apply_save(value: Dictionary) -> void:
	knowledge = value.knowledge.duplicate(true)
	canonical = value.canonical.duplicate(true)
	trial = value.trial.duplicate(true)
	visited = value.visited.duplicate(true)
	seen_objects = value.seen_objects.duplicate(true)
	hero = value.hero
	episode = value.episode
	dream = value.dream
	running = bool(value.get("running", false))
	replay = bool(value.get("replay", false))
	minigame_success = bool(value.get("minigame_success", false))
	current_screen = value.current_screen
	game_data = value.game_data.duplicate(true)
	game_archive = value.get("game_archive",{}).duplicate(true)
	sound_enabled = bool(value.get("sound_enabled", true))
	normalize(canonical)
	if running:
		normalize(trial)
