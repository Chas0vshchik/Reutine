extends SceneTree

func _initialize() -> void:
	var progress = preload("res://scripts/progress.gd").new()
	progress.storage_path = "user://codex_storage_probe.json"
	progress.backup_path = "user://codex_storage_probe.backup.json"
	progress.begin("alex","alex_room")
	progress.learn("probe")
	if not progress.save_game() or not progress.load_game() or not progress.knows("probe"):
		push_error("Windows user storage failed: "+progress.save_error)
		quit(1)
		return
	for path in [progress.storage_path,progress.backup_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("USER STORAGE: write and reload passed; game save untouched")
	quit()
