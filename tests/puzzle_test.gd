extends SceneTree

const Rules = preload("res://scripts/puzzle_rules.gd")
const Solutions = preload("res://tests/puzzle_solutions.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func texts(node: Node) -> Array:
	var result: Array = []
	if node is Button or node is Label:
		result.append(node.text)
	for child in node.get_children():
		result.append_array(texts(child))
	return result

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for kind in ["packing","network","coffee","parcels"]:
		var data = Rules.create(kind)
		check(Rules.valid(data),kind+": valid initial state")
		check(not Rules.complete(data),kind+": not already solved")
		check(Solutions.solve(data),kind+": solution through allowed actions")
		check(Rules.valid(data),kind+": valid completed state")
	for variant in range(3):
		for kind in ["packing","network"]:
			var varied = Rules.create(kind,variant)
			check(Solutions.solve(varied) and Rules.valid(varied),"Variant is solvable: "+kind+str(variant))
	for variant in range(3):
		for kind in ["packing","network","coffee","parcels","washing"]:
			var changed_rule = Rules.create(kind,variant,true)
			check(Rules.valid(changed_rule) and Solutions.solve(changed_rule) and Rules.valid(changed_rule),"Expanded or varied puzzle is solvable: "+kind+str(variant))
	var packing = Rules.create("packing")
	check(not Rules.place(packing,0,Vector2i(0,0),0),"Bag rejects blocked pocket")
	check(not Rules.place(packing,0,Vector2i(4,1),0),"Bag rejects overhanging item")
	check(Rules.place(packing,0,Vector2i(1,0),0),"Bag accepts legal placement")
	check(not Rules.place(packing,1,Vector2i(1,0),0),"Bag rejects overlapping items")
	check(Rules.cells(0,1) != Rules.cells(0,0),"Rotation changes shape")
	var coffee = Rules.create("coffee")
	Rules.pour(coffee,0.12)
	check(not Rules.release_pour(coffee) and coffee.stage == 0,"Too little coffee does not advance")
	Rules.pour(coffee,0.3)
	check(coffee.overflow and not Rules.complete(coffee),"Overpour cannot count as success")
	var route = Rules.create("parcels")
	check(not Rules.route_to(route,[4,3]),"Route rejects teleporting")
	check(Rules.route_to(route,[0,1]),"Route accepts neighbouring street")
	check(Rules.route_to(route,[0,2]) and route.path.size()==1,"Route supports backtracking")
	check(not Rules.road_open([1,1],[2,1]),"Roadworks block a road")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.state.storage_path = "res://tests/puzzle_save.json"
	game.state.backup_path = "res://tests/puzzle_backup.json"
	game.state.begin("alex","alex_room")
	game.show_location()
	check(game.busy,"Intro locks scene")
	for hotspot in game.hotspots:
		check(hotspot.disabled and hotspot.mouse_filter == Control.MOUSE_FILTER_IGNORE,"Reading disables hit regions")
	var first_dialogue = game.dialog_queue.duplicate(true)
	game.interact("bag","@game")
	check(game.screen == "location" and game.dialog_queue == first_dialogue,"Object click cannot interrupt dialogue")
	while is_instance_valid(game.dialog_panel):
		game.advance_dialogue()
	for hotspot in game.hotspots:
		check(not hotspot.disabled,"Interaction returns after dialogue")
	game.reveal_hotspots()
	check(game.highlights_visible,"Reveal turns on highlighting")
	for hotspot in game.hotspots:
		check(not hotspot.flat and hotspot.get_theme_stylebox("normal").border_width_left == 3,"Reveal uses visible normal borders")
	game.state.learn("alex_day")
	game.show_outcome()
	check(not "Оставить прежний" in texts(game.layer),"First day has no old result despite newly learned day flag")
	game.finish_run(true)
	game.state.begin("alex","alex_room")
	check(game.state.replay,"New run snapshots previous completed day")
	game.state.trial.coffee = true
	game.show_outcome()
	check("Оставить прежний" in texts(game.layer),"Changed replay offers rejection")
	check(not "Знания останутся с вами при любом выборе." in texts(game.layer),"Removed explanatory interface noise")
	game.state.begin("alex","alex_hall")
	game.state.seen_objects.clear()
	game.show_location(false)
	game.show_minigame()
	Rules.place(game.state.game_data,1,Vector2i(1,0),0)
	var kept = game.state.game_data.duplicate(true)
	game.autosave()
	game.show_location(false)
	game.interact("back","@kitchen_back")
	while is_instance_valid(game.dialog_panel): game.advance_dialogue()
	game.state.episode = "alex_hall"
	game.show_location(false)
	game.show_minigame()
	check(game.state.game_data == kept,"Bag progress survives kitchen detour")
	game.show_location(false)
	game.state.begin("alex","alex_lunch")
	game.show_location(false)
	game.show_minigame()
	var microwave = game.puzzle
	microwave.pointer = microwave.MICROWAVE_SWITCH.get_center()
	microwave.press()
	microwave.release()
	microwave._process(2.0)
	microwave.press()
	check(not microwave.finished,"Stopping too early does not finish lunch")
	microwave.press()
	microwave._process(7.0)
	check(microwave.data.overflow and not microwave.finished,"Leaving heat on overheats lunch")
	microwave.press()
	microwave._process(6.0)
	microwave.press()
	check(microwave.finished,"Stopping within the window finishes lunch")
	game.show_location(false)
	# Exact state round-trip for each new puzzle, including a partial board.
	for kind in ["packing","network","coffee","parcels"]:
		game.state.begin("alex","alex_room")
		game.state.current_screen = "minigame"
		game.state.game_data = Rules.create(kind)
		if kind == "packing": Rules.place(game.state.game_data,0,Vector2i(1,0),0)
		if kind == "network": game.state.game_data.board[3] = Rules.rotate_mask(game.state.game_data.board[3])
		if kind == "coffee": Rules.pour(game.state.game_data,0.1)
		if kind == "parcels": Rules.route_to(game.state.game_data,[0,1])
		check(game.state.save_game(),kind+": save partial puzzle")
		var restored = Progress.new()
		restored.storage_path = game.state.storage_path
		restored.backup_path = game.state.backup_path
		var ok = restored.load_game()
		check(ok and restored.restore_numbers(restored.game_data) == restored.restore_numbers(game.state.game_data),kind+": restore partial puzzle exactly")
	# A completed task is not a hotspot and cannot be restarted by direct dispatch either.
	game.state.begin("alex","alex_office")
	game.state.seen_objects.clear()
	game.show_location(false)
	game.show_minigame()
	Solutions.solve(game.state.game_data)
	game.finish_minigame(true)
	while is_instance_valid(game.dialog_panel): game.advance_dialogue()
	check(game.hotspots.size() == 4,"Completed workstation is removed from clickable objects")
	game.interact("computer","@game")
	check(game.screen == "location" and game.state.game_data.is_empty(),"Completed workstation cannot reopen")
	game.state.begin("alex","alex_office")
	# Main scene starts a fresh interaction checklist for a deliberate episode replay.
	game.state.seen_objects.clear()
	game.show_location(false)
	game.show_minigame()
	check(game.screen == "minigame","Intentional new episode run can replay the task")
	game.open_pause()
	check(not game.puzzle.active,"Pause disables puzzle interaction")
	game.close_pause()
	check(game.puzzle.active,"Puzzle resumes after pause")
	for path in [game.state.storage_path,game.state.backup_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	print("PUZZLE / UI CHECKS: %d; FAILURES: %d" % [checks,failures])
	quit(0 if failures == 0 else 1)

