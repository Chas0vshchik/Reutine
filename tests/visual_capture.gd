extends SceneTree

var game: Control

func _initialize() -> void:
	call_deferred("run")

func snap(name_value: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("res://tests/"+name_value+".png")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.state.storage_path = "res://tests/visual_save.json"
	game.state.backup_path = "res://tests/visual_backup.json"
	await snap("menu")
	game.state.begin("alex","alex_room")
	game.show_location()
	await snap("bedroom")
	while is_instance_valid(game.dialog_panel):
		game.advance_dialogue()
	# Real input dispatch: click the bag, then click the first minigame card.
	Input.warp_mouse(Vector2(400,450))
	await process_frame
	var down = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = Vector2(400,450)
	Input.parse_input_event(down)
	var up = down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	if game.screen != "minigame":
		push_error("Mouse hotspot did not open minigame")
		quit(1)
		return
	await snap("packing")
	down.position = Vector2(260,325)
	up.position = down.position
	Input.parse_input_event(down)
	Input.parse_input_event(up)
	await process_frame
	if not "Ключи" in game.state.game_data.picked:
		push_error("Minigame card mouse click failed")
		quit(1)
		return
	game.state.begin("mia","mia_shift")
	game.show_location(false)
	await snap("cafe")
	game.state.episode = "alex_office"
	game.state.hero = "alex"
	game.show_location()
	await snap("office")
	game.show_astral()
	await snap("astral")
	game.choose_hero("mia")
	await snap("dream")
	game.open_pause()
	await snap("pause")
	game.close_pause()
	game.state.knowledge = {"support":true,"drawings":true,"friend":true}
	game.state.canonical = {"coffee":true,"drawing":true,"project":true,"contact":true}
	game.state.trial = game.state.canonical.duplicate(true)
	game.show_outcome()
	await snap("outcome")
	game.show_ending()
	await snap("ending")
	for path in [game.state.storage_path,game.state.backup_path]:
		DirAccess.remove_absolute(path)
	print("VISUAL CAPTURE: 10 screens; mouse hotspot and card passed")
	game.queue_free()
	await process_frame
	quit()
