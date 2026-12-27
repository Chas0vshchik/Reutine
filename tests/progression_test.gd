extends SceneTree

const Progress = preload("res://scripts/progress.gd")
const Story = preload("res://scripts/story.gd")
const Rules = preload("res://scripts/puzzle_rules.gd")
const Solutions = preload("res://tests/puzzle_solutions.gd")
var failures: int = 0
var checks: int = 0
var game: Control

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func close_dialog() -> void:
	while is_instance_valid(game.dialog_panel):
		game.advance_dialogue()

func interact(action: String, key: String = "test") -> void:
	close_dialog()
	game.interact(key,action)
	close_dialog()

func start(who: String, dream: String = "routine", target: String = "") -> void:
	game.state.begin(who,Story.STARTS[who] if target.is_empty() else target,dream)
	game.state.seen_objects.clear()
	game.show_location(false)

func next() -> void:
	close_dialog()
	if game.state.episode == "alex_lunch":
		game.show_minigame(); Solutions.solve(game.state.game_data); game.finish_minigame(true); close_dialog()

	if game.state.episode == "alex_afternoon":
		game.show_minigame()
		var scenario = Rules.verification_case(game.state.game_data)
		var wrong_row: int = (scenario[0].find(scenario[2])+1)%6
		game.puzzle.pointer = game.puzzle.verification_row(0,wrong_row).get_center()
		game.puzzle.press()
		check(not game.state.game_data.missing_found,"Incorrect selection leaves the puzzle open")
		for column in range(2):
			var row: int = scenario[column].find(scenario[column+2])
			game.puzzle.pointer = game.puzzle.verification_row(column,row).get_center()
			game.puzzle.press()
		check(game.puzzle.finished,"Afternoon checks complete through monitor controls")
		game.finish_minigame(true); close_dialog()
		game.interact("send","@office_send"); close_dialog()
	game.go_next()
	if game.state.episode == "alex_lunch":
		close_dialog()
		next()
		if game.state.episode == "alex_afternoon":
			close_dialog()
			next()
	close_dialog()

func complete_game() -> void:
	if game.state.episode == "alex_room":
		game.interact("alarm","Осмотрено"); close_dialog()
		game.go_next(); close_dialog()
		game.show_minigame(); Solutions.solve(game.state.game_data); game.finish_minigame(true); close_dialog()
		game.go_next(); close_dialog()
	game.show_minigame()
	check(Solutions.solve(game.state.game_data),"Visual puzzle has a playable solution")
	game.finish_minigame(true)
	close_dialog()
	var finished_episode = game.state.episode
	game.show_minigame()
	check(game.screen == "location" and game.state.episode == finished_episode,"Completed task cannot reopen")

func finish() -> void:
	check(game.screen == "outcome","Day must reach confirmation")
	game.finish_run(true)

func mia_day(courage: bool = false) -> void:
	start("mia","courage" if courage else "routine")
	interact("@drawings","sketch")
	next()
	complete_game()
	if game.state.event("coffee"):
		var handover: Button
		for hotspot in game.hotspots:
			check(hotspot.get_meta("object_key") != "window","Window is unavailable when Alex visits")
			if hotspot.get_meta("object_key") == "cup": handover = hotspot
		check(is_instance_valid(handover),"Handover is available after brewing")
		if is_instance_valid(handover): handover.pressed.emit()
		close_dialog()
		check(game.seen("cup"),"Handover registers the served order")
	else:
		interact("@mia_window","window")
	next()
	interact("@support","support")
	complete_game()
	next()
	finish()

func sam_day(listen: bool = false) -> void:
	start("sam","listen" if listen else "routine")
	interact("@friend","phone")
	complete_game()
	next()
	interact("@help","help")
	next()
	interact("@support","support")
	next()
	next()
	finish()

func alex_day(coffee: bool = false) -> void:
	start("alex","coffee" if coffee else "routine")
	complete_game()
	next()
	if coffee:
		interact("@cafe","cafe")
		interact("@cup","cup")
		next()
	else:
		next()
	complete_game()
	interact("@project","colleague")
	next()
	next()
	finish()

func _initialize() -> void:
	call_deferred("run")

func fresh() -> void:
	game.state = Progress.new()
	game.state.storage_path = "res://tests/test_save.json"
	game.state.backup_path = "res://tests/test_backup.json"

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for order in [["mia","sam"],["sam","mia"]]:
		fresh()
		check(Story.available_heroes(game.state) == ["alex"],"Only Alex before astral")
		alex_day()
		check(game.state.knows("astral"),"First day unlocks astral")
		check(Story.available_heroes(game.state).size() == 3,"Three heroes after astral")
		for who in order:
			if who == "mia": mia_day()
			else: sam_day()
		check(game.state.knows("drawings"),"Mia unlocks coffee dream")
		check(game.state.knows("friend"),"Sam reveals friend")
		check(not game.state.canonical.contact,"No premature ending")
		start("alex","coffee","alex_hall")
		game.show_minigame()
		check(Rules.bag_size(game.state.game_data) == Vector2i(6,4),"Coffee repeat expands the bag")
		check(game.state.game_data.placements.size() == 5,"Coffee repeat has five pieces")
		alex_day(true)
		check(game.state.canonical.coffee,"Coffee visit committed")
		check(not game.state.canonical.drawing,"Coffee alone cannot create drawing")
		mia_day()
		check(game.state.knows("support"),"Evening support unlocks courage")
		check(not game.state.canonical.drawing,"Ordinary dream cannot create drawing")
		mia_day(true)
		check(game.state.canonical.drawing,"Courage creates drawing")
		# Replay known office, restore predecessors and show the actual consequence.
		start("alex","routine","alex_office")
		complete_game()
		interact("@project","colleague")
		next()
		next()
		finish()
		check(game.state.canonical.project,"Project conversation committed")
		sam_day(true)
		check(game.state.canonical.contact,"Final call committed in either order")
		check(game.screen == "ending","Chapter ends")
		# Rejecting a worse run preserves events but not ignorance.
		var previous = game.state.canonical.duplicate(true)
		game.state.begin("alex","alex_room")
		game.state.learn("new_fact")
		game.state.finish(false)
		check(game.state.canonical == previous,"Reject keeps former version")
		check(game.state.knows("new_fact"),"Reject preserves knowledge")
		game.state.begin("alex","alex_room")
		game.state.finish(true)
		check(not game.state.canonical.coffee and not game.state.canonical.drawing and not game.state.canonical.project and not game.state.canonical.contact,"Early change invalidates dependents")
		check(game.state.knows("drawing"),"Recomputed events preserve knowledge")
	# Persistence, exact minigame restoration, backup fallback, malformed data.
	fresh()
	game.state.begin("alex","alex_room","coffee")
	game.state.current_screen = "minigame"
	game.state.game_data = Rules.create("packing")
	game.state.game_data.remaining = 12.5
	Rules.place(game.state.game_data,0,Vector2i(1,0),0)
	check(game.state.save_game(),"First save succeeds")
	game.state.learn("backup_fact")
	check(game.state.save_game(),"Replacing save succeeds")
	var loaded = Progress.new()
	loaded.storage_path = game.state.storage_path
	loaded.backup_path = game.state.backup_path
	check(loaded.load_game(),"Load succeeds")
	check(loaded.dream == "coffee" and loaded.game_data.remaining == 12.5 and loaded.game_data.placements[0] == [1,0],"Exact minigame restoration")
	check(loaded.knows("backup_fact"),"Knowledge round trip")
	var broken = FileAccess.open(game.state.storage_path,FileAccess.WRITE)
	broken.store_string("{broken")
	broken.close()
	check(loaded.load_game(),"Corrupted primary loads backup")
	check(not loaded.valid_save({"version":1}),"Incomplete save rejected")
	# UI state must not save transient replay screen names.
	game.state = loaded
	game.show_astral()
	game.show_replays()
	game.save_now()
	check(game.state.current_screen == "astral","Replay UI saves a valid resume point")
	for path in [loaded.storage_path,loaded.backup_path]:
		DirAccess.remove_absolute(path)
	print("CHECKS: %d; FAILURES: %d" % [checks,failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
