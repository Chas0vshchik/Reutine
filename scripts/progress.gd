class_name ReutineProgress
extends RefCounted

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
var minigame_success: bool = false
var current_screen: String = "location"
var game_data: Dictionary = {}
var save_error: String = ""
var storage_path: String = SAVE_PATH
var backup_path: String = BACKUP_PATH

func knows(key: String) -> bool:
	return bool(knowledge.get(key, false))

func learn(key: String) -> void:
	knowledge[key] = true

func event(key: String) -> bool:
	return bool(trial.get(key, canonical.get(key, false)))

func begin(who: String, start: String, selected_dream: String = "routine") -> void:
	hero = who
	episode = start
	dream = selected_dream
	trial = canonical.duplicate(true)
	running = true
	minigame_success = false
	current_screen = "location"
	game_data = {}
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
	if accept:
		canonical = trial.duplicate(true)
		normalize(canonical)
	trial.clear()
	running = false
	current_screen = "astral"
	game_data = {}

func pack() -> Dictionary:
	return {"version": 1, "knowledge": knowledge, "canonical": canonical, "trial": trial,
		"visited": visited, "seen_objects": seen_objects, "hero": hero, "episode": episode,
		"dream": dream, "running": running, "minigame_success": minigame_success,
		"current_screen": current_screen, "game_data": game_data}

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
		var parsed = parser.data
		if valid_save(parsed):
			apply_save(parsed)
			return true
	return false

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
	return value.hero in ["alex", "mia", "sam"] and value.current_screen in ["location", "astral", "dream", "minigame", "outcome", "ending"]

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
	minigame_success = bool(value.get("minigame_success", false))
	current_screen = value.current_screen
	game_data = value.game_data.duplicate(true)
	normalize(canonical)
	if running:
		normalize(trial)
