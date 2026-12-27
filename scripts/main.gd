extends Control

const Progress = preload("res://scripts/progress.gd")
const Story = preload("res://scripts/story.gd")
const Art = preload("res://scripts/room_art.gd")
const Puzzle = preload("res://scripts/visual_puzzle.gd")
const PuzzleRules = preload("res://scripts/puzzle_rules.gd")
const BG = Color("20232e")
const CREAM = Color("eee0c7")
const MUTED = Color("a8a5a8")
const ACCENT = Color("dbb184")
var state: ReutineProgress = Progress.new()
var layer: Control
var art: ReutineRoomArt
var tooltip: Label
var dialog_panel: Panel
var dialog_queue: Array = []
var dialog_done: Callable
var hotspots: Array[Button] = []
var clock: float = 0.0
var busy: bool = false
var notification: Label
var screen: String = "menu"
var dream_hero: String = "alex"
var replay_target: String = ""
var pause_panel: Panel
var exit_warning: Panel
var click_player: AudioStreamPlayer
var puzzle: ReutineVisualPuzzle
var hint_button: Button
var highlight_generation: int = 0
var highlights_visible: bool = false

func _ready() -> void:
	var theme_value = Theme.new()
	theme_value.default_font_size = 19
	theme_value.set_color("font_color", "Label", CREAM)
	theme_value.set_color("font_color", "Button", CREAM)
	theme_value.set_color("font_hover_color", "Button", Color.WHITE)
	theme = theme_value
	setup_sound()
	show_menu()
	if "--smoke-capture" in OS.get_cmdline_user_args():
		state.storage_path = "res://tests/capture_save.json"
		state.backup_path = "res://tests/capture_backup.json"
		state.begin("mia", "mia_shift")
		show_location(false)
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://tests/prototype.png")
		get_tree().quit()

func setup_sound() -> void:
	click_player = AudioStreamPlayer.new()
	add_child(click_player)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes = PackedByteArray()
	bytes.resize(1323*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1107
	for i in range(1323):
		var envelope = exp(-float(i)/150.0)
		var sample = int(rng.randf_range(-1,1)*envelope*3800)
		bytes.encode_s16(i*2,sample)
	stream.data = bytes
	click_player.stream = stream

func click_sound() -> void:
	if state.sound_enabled:
		click_player.play()

func style(color: Color, border: Color = Color.TRANSPARENT, width: int = 0, radius: int = 8) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 18
	return s

func panel(rect: Rect2, parent: Node = layer, color: Color = BG) -> Panel:
	var item = Panel.new()
	item.position = rect.position
	item.size = rect.size
	item.add_theme_stylebox_override("panel", style(color, Color("51484c"), 1))
	parent.add_child(item)
	return item

func label_at(value: String, rect: Rect2, size_value: int = 20, color: Color = CREAM, parent: Node = layer) -> Label:
	var item = Label.new()
	item.text = value
	item.position = rect.position
	item.add_theme_font_size_override("font_size", size_value)
	item.add_theme_color_override("font_color", color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.add_theme_constant_override("line_spacing",0)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.size = rect.size
	return item

func apply_button_art(item: Button, primary: bool) -> void:
	var family = "primary" if primary else "secondary"
	for button_state in ["normal", "hover", "pressed", "disabled"]:
		var image_state = "normal" if button_state == "disabled" else button_state
		var texture = Art.art_texture("ui/button_"+family+"_"+image_state)
		if texture == null:
			continue
		var skin = StyleBoxTexture.new()
		skin.texture = texture
		for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			skin.set_texture_margin(edge, 12)
			skin.set_content_margin(edge, 8)
		if button_state == "disabled":
			skin.modulate_color = Color(0.65,0.65,0.65,0.7)
		item.add_theme_stylebox_override(button_state,skin)

func button(value: String, rect: Rect2, callback: Callable, parent: Node = layer, primary: bool = false) -> Button:
	var item = Button.new()
	item.text = value
	item.position = rect.position
	item.size = rect.size
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_stylebox_override("normal", style(Color("6b5149") if primary else Color("2b2e3a"), Color("80685a") if primary else Color("514c55"), 1))
	item.add_theme_stylebox_override("hover", style(Color("785f53"), ACCENT, 1))
	item.add_theme_stylebox_override("pressed", style(Color("4c4143"), ACCENT, 1))
	item.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, ACCENT, 2))
	apply_button_art(item,primary)
	var icon_name: String = {"☰":"menu", "←":"back", "?":"hint", "Закрыть":"close"}.get(value,"")
	if not icon_name.is_empty():
		var icon_texture = Art.art_texture("ui/interface_icon_"+icon_name)
		if icon_texture:
			item.icon = icon_texture
			item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			item.expand_icon = true
			item.add_theme_constant_override("icon_max_width",32)
			item.text = ""
			item.tooltip_text = {"menu":"Меню","back":"Назад","hint":"Подсказка","close":"Закрыть"}[icon_name]
	item.pressed.connect(click_sound)
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

func reset_view(kind: String, location: String = "astral") -> void:
	if is_instance_valid(layer):
		remove_child(layer)
		layer.queue_free()
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	screen = kind
	busy = false
	hotspots.clear()
	dialog_panel = null
	pause_panel = null
	notification = null
	puzzle = null
	hint_button = null
	highlight_generation += 1
	highlights_visible = false
	art = Art.new()
	art.location = location
	art.episode = state.episode
	art.coffee_visit = state.event("coffee")
	art.person = state.hero
	art.night = state.episode.ends_with("home") or state.episode.ends_with("evening") or state.episode == "sam_call"
	art.ink = state.event("drawing")
	art.fourth_revealed = bool(state.canonical.contact)
	art.visitor = "alex" if state.episode == "mia_shift" else "sam" if state.episode == "mia_evening" else "mia"
	art.size = Vector2(1280,720)
	layer.add_child(art)

func header(_title: String, _subtitle: String = "") -> void:
	var menu_button = button("☰",Rect2(1210,16,50,50),open_pause)
	menu_button.tooltip_text = "Меню"
	menu_button.add_theme_font_size_override("font_size",28)

func notify(value: String) -> void:
	if is_instance_valid(notification):
		notification.queue_free()
	notification = label_at(value,Rect2(800,77,446,42),16,ACCENT)
	var notice = notification
	get_tree().create_timer(4.0).timeout.connect(func():
		if is_instance_valid(notice):
			notice.queue_free())

func save_now() -> void:
	if screen == "menu":
		return
	if screen in ["location", "astral", "minigame", "outcome", "ending"]:
		state.current_screen = screen
	if screen == "minigame" and state.game_data.get("kind") == "packing":
		state.game_data["remaining"] = clock
	if state.save_game():
		notify("Сохранено")
	else:
		notify(state.save_error)

func autosave() -> void:
	if not state.save_game():
		notify(state.save_error)

func show_menu() -> void:
	reset_view("menu", "menu")
	var wordmark = Art.art_texture("ui/reutine_wordmark")
	if wordmark:
		var logo = TextureRect.new()
		logo.texture = wordmark
		logo.position = Vector2(76,120)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(logo)
		logo.size = Vector2(475,142.5)
	else:
		label_at("Re:utine",Rect2(90,145,700,110),86,CREAM)
	label_at("ГЛАВА I  /  ЕЩЁ ОДНО УТРО",Rect2(98,275,700,40),19,ACCENT)
	var saved = FileAccess.file_exists(Progress.SAVE_PATH) or FileAccess.file_exists(Progress.BACKUP_PATH)
	if saved:
		button("Продолжить",Rect2(98,477,280,54),continue_game,layer,true)
	button("Новая история",Rect2(98,545 if saved else 477,280,54),confirm_new if saved else new_game)
	button("Выйти",Rect2(98,612 if saved else 545,280,48),func(): get_tree().quit())

func confirm_new() -> void:
	var overlay = modal("Начать заново?", "Текущее сохранение будет заменено после начала новой истории.")
	button("Начать",Rect2(40,195,220,48),new_game,overlay,true)
	button("Отмена",Rect2(280,195,220,48),func(): overlay.queue_free(),overlay)

func new_game() -> void:
	state = Progress.new()
	state.begin("alex","alex_room")
	state.learn("started")
	show_prologue()

func show_prologue() -> void:
	reset_view("prologue","dream")
	label_at("Ещё одно утро",Rect2(0,250,1280,95),57).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_at("17 октября  /  07:10",Rect2(0,370,1280,40),23,ACCENT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("Проснуться",Rect2(440,505,400,55),func(): show_location(),layer,true)

func continue_game() -> void:
	if not state.load_game():
		notify("Сохранение не удалось прочитать. Начните новую историю.")
		return
	if state.running and not Story.EPISODES.has(state.episode):
		notify("В сохранении неизвестный эпизод.")
		return
	match state.current_screen:
		"astral": show_astral()
		"minigame": show_minigame(true)
		"outcome": show_outcome()
		"ending": show_ending()
		_: show_location()

func open_pause() -> void:
	if is_instance_valid(pause_panel):
		return
	busy = true
	sync_interaction()
	if is_instance_valid(puzzle):
		puzzle.suspend()
	pause_panel = modal("Пауза", "")
	if state.knows("astral") and state.running:
		button("Вернуться в астрал",Rect2(40,100,460,45),confirm_astral_exit,pause_panel)
	button("Продолжить",Rect2(40,165,460,45),close_pause,pause_panel,true)
	button("Сохранить игру",Rect2(40,220,220,45),save_now,pause_panel)
	button("Главное меню",Rect2(280,220,220,45),func():
		save_now()
		show_menu(),pause_panel)
	button("Звуки интерфейса: " + ("вкл." if state.sound_enabled else "выкл."),Rect2(40,275,460,40),func():
		state.sound_enabled = not state.sound_enabled
		close_pause()
		open_pause(),pause_panel)

func confirm_astral_exit() -> void:
	var warning = modal("Вернуться в астрал?", "Прогресс текущего дня не будет сохранён.")
	exit_warning = warning
	button("Вернуться",Rect2(40,195,220,48),func():
		state.trial.clear()
		state.running = false
		state.game_data.clear()
		state.game_archive.clear()
		show_astral(),warning,true)
	button("Отмена",Rect2(280,195,220,48),func(): warning.queue_free(),warning)

func close_pause() -> void:
	if is_instance_valid(exit_warning) and not exit_warning.is_queued_for_deletion():
		exit_warning.queue_free()
		return
	if is_instance_valid(pause_panel):
		pause_panel.queue_free()
	pause_panel = null
	busy = is_instance_valid(dialog_panel)
	sync_interaction()
	if is_instance_valid(puzzle):
		puzzle.active = not busy and not puzzle.finished

func modal(title: String, text: String) -> Panel:
	var shade = Panel.new()
	shade.size = Vector2(1280,720)
	shade.add_theme_stylebox_override("panel",style(Color(0.04,0.06,0.1,0.85)))
	layer.add_child(shade)
	var item = panel(Rect2(370,190,540,330),shade,Color("262936"))
	item.clip_contents = true
	label_at(title,Rect2(40,25,460,50),29,CREAM,item)
	label_at(text,Rect2(40,84,460,90),19,MUTED,item)
	# Freeing the inner panel also removes its full-screen input blocker.
	item.tree_exited.connect(func():
		if is_instance_valid(shade) and not shade.is_queued_for_deletion():
			shade.queue_free())
	return item

func show_location(with_intro: bool = true) -> void:
	var data: Dictionary = Story.EPISODES[state.episode]
	state.current_screen = "location"
	state.visited[state.episode] = true
	reset_view("location",data.art)
	header(data.title,"%s  •  %s  •  %s" % [Story.NAMES[state.hero],Progress.DATE,data.time])
	tooltip = label_at("",Rect2(0,656,1280,42),18)
	tooltip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tooltip.add_theme_color_override("font_shadow_color",Color("141119"))
	tooltip.add_theme_constant_override("shadow_outline_size",6)
	hint_button = button("",Rect2(1150,16,50,50),reveal_hotspots)
	hint_button.tooltip_text = "Подсветить предметы"
	var bulb = Control.new()
	bulb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_button.add_child(bulb)
	bulb.draw.connect(func():
		var gold = Color("ffd18a")
		bulb.draw_circle(Vector2(25,21),13,Color(1,0.68,0.25,0.16))
		bulb.draw_circle(Vector2(25,21),6,gold,true,-1,true)
		bulb.draw_line(Vector2(22,29),Vector2(28,29),gold,2,true)
		bulb.draw_line(Vector2(23,33),Vector2(27,33),gold,2,true)
		for direction in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
			bulb.draw_line(Vector2(25,21)+direction*9,Vector2(25,21)+direction*12,gold,2,true))
	for object_data in data.objects:
		make_hotspot(object_data)
	autosave()
	if with_intro:
		var lines: Array = data.intro.duplicate(true)
		if state.episode == "alex_room" and state.dream == "coffee":
			lines = [["Алекс","Если быстро соберусь, успею зайти за кофе."]]
		if state.episode == "mia_room" and state.dream == "courage":
			lines.append(["Мия","Странный сон. Просто рисовала, и всё. Никто не смотрел через плечо."])
		if state.episode == "mia_shift" and state.event("coffee"):
			lines = [["Мия","Он сегодня зашёл. Маленький с молоком, как раньше."], ["Алекс","Доброе утро. На вынос, пожалуйста."], ["Мия","Сейчас сделаю."]]
		if state.episode == "sam_call" and not seen("call"):
			dialogue(lines,func():
				call_scene()
				autosave())
		else:
			dialogue(lines)

const ART_ZONES = {
	"alex_room":{"alarm":[284,350,104,57],"notes":[534,172,278,184],"door":[1058,44,216,510]},
	"alex_hall":{"bag":[530,345,195,195],"back":[12,195,275,359],"weather":[70,55,230,138],"door":[850,50,304,507]},
	"alex_home":{"notes":[530,185,286,180],"alarm":[282,345,115,70],"bed":[8,485,430,210]},
	"alex_kitchen":{"breakfast":[20,426,372,140],"water":[460,240,130,130],"note":[985,188,51,63],"exit":[1115,64,158,573]},
	"mia_room":{"alarm":[303,414,76,53],"sketch":[322,339,218,76],"plant":[174,46,132,180],"door":[17,34,119,615]},
	"sam_room":{"phone":[198,515,112,68],"bag":[940,382,183,181],"notes":[525,512,110,66],"door":[793,35,221,446]},
	"alex_street":{"cafe":[369,200,150,360],"notice":[595,220,110,145],"office":[1090,220,175,350]},
	"sam_deliveries":{"cafe":[1075,400,185,175],"notice":[915,225,120,160],"help":[308,148,361,437]},
	"sam_call":{"cafe":[56,175,470,356],"exit":[1115,209,155,360]},
	"alex_office":{"computer":[355,303,382,217],"colleague":[752,111,290,422],"plant":[45,410,178,150],"shelf":[28,28,315,346],"exit":[1115,88,150,440]},
	"alex_afternoon":{"check":[355,303,382,217],"draft":[840,573,334,84],"send":[356,582,322,64],"colleague":[752,111,290,422],"exit":[1150,80,125,430]},
	"alex_lunch":{"lunch":[74,233,449,196],"message":[932,474,112,54],"exit":[1074,55,176,345]},
	"alex_cafe":{"cup":[607,443,88,106],"sketch":[880,473,181,90],"door":[1079,49,164,458]},
	"mia_shift":{"machine":[8,345,295,205],"window":[940,15,310,310],"exit":[265,85,155,250]},
	"mia_evening":{"sam":[475,117,252,385],"dishes":[224,508,148,82],"sketch":[880,467,196,98],"exit":[1079,49,164,458]},
	"sam_evening":{"mia":[382,130,231,369],"phone":[891,493,167,76],"exit":[1079,49,164,458]}
}

func make_hotspot(data: Array) -> void:
	if seen(str(data[0])) or (data[3] == "@game" and seen("game")):
		return
	if state.episode == "mia_shift":
		if data[0] == "window" and state.event("coffee"):
			return
		if data[0] == "cup" and (not state.event("coffee") or not seen("game")):
			return
	var r: Array = ART_ZONES.get(state.episode,{}).get(data[0],data[2])
	var item = Button.new()
	item.position = Vector2(r[0],r[1])
	item.size = Vector2(r[2],r[3])
	item.set_meta("object_key",str(data[0]))
	item.flat = false
	item.focus_mode = Control.FOCUS_NONE
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.tooltip_text = data[1]
	item.add_theme_stylebox_override("normal",style(Color.TRANSPARENT))
	item.add_theme_stylebox_override("disabled",style(Color.TRANSPARENT))
	item.add_theme_stylebox_override("hover",style(Color(0.95,0.8,0.6,0.10),ACCENT,2))
	item.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,ACCENT,2))
	item.pressed.connect(func():
		if not busy:
			click_sound()
			interact(data[0],data[3]))
	item.mouse_entered.connect(func():
		if not busy and is_instance_valid(tooltip):
			tooltip.text = data[1])
	item.mouse_exited.connect(func():
		if is_instance_valid(tooltip):
			tooltip.text = "")
	if data[3] == "@mia_cup":
		item.text = data[1]
		apply_button_art(item,true)
	layer.add_child(item)
	hotspots.append(item)

func reveal_hotspots() -> void:
	if busy:
		return
	highlight_generation += 1
	var generation = highlight_generation
	highlights_visible = true
	paint_hotspots()
	get_tree().create_timer(3).timeout.connect(func():
		if generation == highlight_generation:
			highlights_visible = false
			paint_hotspots())

func paint_hotspots() -> void:
	for h in hotspots:
		if not is_instance_valid(h):
			continue
		h.add_theme_stylebox_override("normal",style(Color(0.95,0.8,0.6,0.18),ACCENT,3) if highlights_visible else style(Color.TRANSPARENT))
		h.add_theme_stylebox_override("hover",style(Color(0.95,0.8,0.6,0.25 if highlights_visible else 0.1),ACCENT,3 if highlights_visible else 2))

func sync_interaction() -> void:
	for h in hotspots:
		if is_instance_valid(h):
			h.disabled = busy
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE if busy else Control.MOUSE_FILTER_STOP
			h.mouse_default_cursor_shape = Control.CURSOR_ARROW if busy else Control.CURSOR_POINTING_HAND
	if is_instance_valid(hint_button):
		hint_button.disabled = busy
	if busy and is_instance_valid(tooltip):
		tooltip.text = ""

func dialogue(lines: Array, on_done: Callable = Callable()) -> void:
	dialog_queue = []
	var pattern = RegEx.new()
	pattern.compile("[^.!?…]+[.!?…]*[»\"]?")
	for entry in lines:
		var page = ""
		for match_value in pattern.search_all(str(entry[1])):
			var sentence = match_value.get_string().strip_edges()
			if sentence.is_empty(): continue
			var combined = page+(" " if not page.is_empty() else "")+sentence
			if not page.is_empty() and ThemeDB.fallback_font.get_multiline_string_size(combined,HORIZONTAL_ALIGNMENT_LEFT,970,20).y>82:
				dialog_queue.append([entry[0],page])
				page = sentence
			else: page = combined
		if not page.is_empty(): dialog_queue.append([entry[0],page])
	dialog_done = on_done
	busy = true
	sync_interaction()
	advance_dialogue()

func advance_dialogue() -> void:
	if is_instance_valid(dialog_panel):
		remove_dialog()
	if dialog_queue.is_empty():
		busy = false
		sync_interaction()
		if dialog_done.is_valid():
			var callback = dialog_done
			dialog_done = Callable()
			callback.call()
		return
	var entry: Array = dialog_queue.pop_front()
	dialog_panel = panel(Rect2(15,554,1250,154),layer,Color("252734"))
	dialog_panel.clip_contents = true
	label_at(str(entry[0]),Rect2(25,12,940,27),18,ACCENT,dialog_panel)
	var text_size = 20
	while text_size>14 and ThemeDB.fallback_font.get_multiline_string_size(str(entry[1]),HORIZONTAL_ALIGNMENT_LEFT,970,text_size).y>90:
		text_size -= 1
	label_at(str(entry[1]),Rect2(25,45,970,100),text_size,CREAM,dialog_panel)
	button("Далее  →" if not dialog_queue.is_empty() else "Закрыть",Rect2(1050,80,170,48),advance_dialogue,dialog_panel,true)

func remove_dialog() -> void:
	if is_instance_valid(dialog_panel):
		dialog_panel.get_parent().remove_child(dialog_panel)
		dialog_panel.queue_free()
	dialog_panel = null

func say(text: String, name_value: String = "") -> void:
	dialogue([[Story.NAMES[state.hero] if name_value.is_empty() else name_value,text]])

func mark_object(key: String) -> void:
	state.seen_objects[state.episode+":"+key] = true
	for index in range(hotspots.size()-1,-1,-1):
		var hotspot = hotspots[index]
		if hotspot.get_meta("object_key","") == key:
			hotspots.remove_at(index)
			hotspot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hotspot.hide()
			hotspot.queue_free()

func seen(key: String) -> bool:
	return bool(state.seen_objects.get(state.episode+":"+key,false))

func interact(key: String, action: String) -> void:
	if busy or seen(key):
		return
	if not action.begins_with("@"):
		mark_object(key)
		say(action)
		autosave()
		return
	if action not in ["@next", "@game", "@cafe", "@mia_cup", "@office_send", "@kitchen_back"]:
		mark_object(key)
	match action:
		"@kitchen_back":
			autosave()
			state.game_data = {}
			state.episode = "alex_kitchen"
			show_location(false)
		"@office_send":
			if not seen("game"):
				say("Сначала проверю исправление. Вчера уже отправлял наспех.")
			else:
				mark_object(key)
				say("Изменения отправлены. Написал коллеге, какие случаи проверил.
Можно выключить компьютер.")
		"@next": go_next()
		"@game":
			if not seen("game"):
				show_minigame()
		"@cafe":
			if state.dream == "coffee" and state.minigame_success:
				state.trial["coffee"] = true
				state.trial["drawing"] = bool(state.canonical.drawing)
				state.episode = "alex_cafe"
				show_location()
			else:
				say("Хорошо бы зайти. Но до работы осталось впритык.\nЗначит, в другой раз.")
		"@cup":
			mark_object("cup")
			if state.event("drawing"):
				state.learn("saw_drawing")
				say("Подождите. Это я? Даже воротник, который вечно загибается…\nСпасибо. Крышку не надо, я аккуратно донесу.")
			else:
				say("Молоко ещё горячее. На стакане только название кофейни.\nМия будто хочет что-то сказать, но уже берётся за следующий заказ.")
		"@project":
			mark_object("colleague")
			if state.event("drawing"):
				state.trial["project"] = true
				state.learn("project")
				dialogue([["Алекс","Слушай, ты же помогал брату открывать мастерскую? Можно как-нибудь спросить тебя про аренду?"],["Коллега","Можно сейчас. Ты что-то надумал?"],["Алекс","Пока считаю. Есть одна идея."],["Коллега","Покажи после обеда. Может, подскажу, где ты лишнего насчитал."]])
			else:
				dialogue([["Коллега","Как выходные планируешь?"],["Алекс","Ещё не решил. Наверное, дома."],["Алекс","Про черновики опять промолчал. Тут и так все заняты."]])
		"@notes":
			say("Открыл файл с расчётами. Вписал: «Показать в пятницу».\nХотя бы теперь у этого есть день." if state.event("project") else "Открыл файл с расчётами. Поменял одно число. Закрыл.\nВ следующий раз надо сесть всерьёз.")
		"@drawings":
			mark_object("sketch")
			state.learn("drawings")
			dialogue([["Мия","У этого нос кривой. Хотя у человека он тоже был кривой."],["Мия","На стену не повешу. Пусть пока здесь полежит."],["", "На одном листе — человек в светлом пальто у окна кофейни.\nГде-то вы уже видели это пальто."]])
		"@mia_window":
			if not state.event("coffee"):
				mia_window_scene()
			else:
				say("С улицы его легче узнать по пальто. Сегодня он наконец зашёл.")
		"@mia_cup":
			if not state.event("coffee"):
				say("Стакан пока пустой. Человек в светлом пальто уже скрылся за углом.")
			elif not seen("game"):
				say("Сначала приготовлю кофе. Рисовать на пустом стакане — плохая примета.")
			elif state.dream == "courage" and state.knows("support"):
				state.trial["drawing"] = true
				state.learn("drawing")
				mark_object("cup")
				art.ink = true
				art.queue_redraw()
				dialogue([["Мия","Просто две линии. Нет, три."],["Алекс","Это мне?"],["Мия","Да. Пока кофе готовился… Если не нравится, я заменю стакан."],["Алекс","Нравится. Я только на рисунке выгляжу чуть спокойнее."],["Мия","Так я вас обычно вижу. Через стекло."]])
			else:
				state.learn("insecurity")
				mark_object("cup")
				dialogue([["Мия","Хотела нарисовать… Нет. Он подумает, что я разглядываю посетителей."],["Мия","Ваш кофе. Хорошего дня."],["Алекс","И вам."]])
		"@support": support_scene()
		"@friend":
			mark_object("phone")
			state.learn("friend")
			dialogue([["", "Вчера, 23:48\n«Ты завтра в нашем районе будешь?»\nОтвет Сэма: «Если велосипед не развалится :)»"],["Сэм","Он так и не ответил. Наверное, занят."],["Сэм","В последнее время он всё время занят."]])
		"@help":
			mark_object("help")
			state.learn("helped")
			dialogue([["Сэм","Давайте ручку. До какого этажа?"],["Женщина","Да я сама, только дверь…"],["Сэм","Всё равно наверх иду."],["Женщина","Третий. И заберите яблоко из сумки. Только не спорьте, мне столько не съесть."],["Сэм","Тогда два. Одно человеку, который мне чай наливает."]])
		"@call": call_scene()
	autosave()

func mia_window_scene() -> void:
	mark_object("window")
	state.learn("drawings")
	art.window_view = true
	art.queue_redraw()
	dialogue([["Мия","Вон он, в светлом пальто. Каждый день проходит мимо примерно в одно время. Хотела бы с ним поговорить, если как-нибудь зайдёт."]],func():
		art.window_view = false
		art.queue_redraw())
	autosave()

func support_scene() -> void:
	mark_object("support")
	if state.event("coffee"):
		state.learn("support")
		state.learn("insecurity")
		var lines: Array = [["Сэм","Снова рисуешь на чеках?"],["Мия","На чеках можно. Их всё равно выбросят."],["Сэм","Жаль. У тебя там человек с собакой хороший."],["Мия","Тебе легко. Ты с кем угодно можешь заговорить."],["Сэм","Да я половину времени адрес спрашиваю."],["Мия","Я сегодня хотела отдать рисунок посетителю. Потом решила, что странно."],["Сэм","Не знаю. Мне было бы приятно. Если бы совсем не похож — я бы маме отправил."],["Мия","Мама бы узнала?"],["Сэм","Мама бы сказала, что я похудел."]]
		if state.event("drawing"):
			lines = [["Мия","Сегодня отдала рисунок. Представляешь, он не попросил другой стакан."],["Сэм","А должен был?"],["Мия","Не знаю. Я уже приготовила запасной."],["Сэм","Оставь. Завтра ещё кто-нибудь придёт."],["Мия","Тебе правда легко с людьми."],["Сэм","Не со всеми. Есть один человек… Я всё отшучиваюсь. Кажется, зря."]]
		dialogue(lines)
	else:
		dialogue([["Сэм","Яблоко будешь? Мне за доставку выдали."],["Мия","Тогда чай за мой счёт."],["Сэм","Выгодный день. Надо чаще придерживать двери."]])

func call_scene() -> void:
	mark_object("call")
	state.learn("friend")
	if Story.can_contact(state):
		state.trial["contact"] = true
		state.learn("contact")
		dialogue([["Сэм","Привет. Ты спрашивал, буду ли я в районе. Что-то нужно?"],["Знакомый","Нет. Уже неважно."],["Сэм","Я тогда отшутился. Прости. Ты как вообще?"],["Знакомый","Не очень."],["Сэм","Я могу зайти. Или просто постоять здесь с телефоном."],["Знакомый","Помнишь объявление? О пропавшем человеке."],["Сэм","У восьмого дома?"],["Знакомый","Сегодня про него пришла новость. Я всё перечитываю. Там одна вещь не сходится."],["Сэм","Расскажешь?"],["Знакомый","Только не по телефону. Приходи."]])
	elif state.dream == "listen" and state.knows("support"):
		dialogue([["Сэм","Привет. У тебя всё нормально?"],["Знакомый","Потом поговорим. Можно?"],["Сэм","Да. Я рядом, если что."],["", "Разговор ещё не сложился.\nВ других историях этого дня осталось что-то незавершённое."]])
	else:
		dialogue([["Сэм","Ну что, живой? Я сегодня шесть этажей пешком прошёл."],["Знакомый","Ага. Слушай, я сейчас не могу."],["Сэм","Тогда до связи."],["Сэм","Опять как-то не вовремя."]])

func go_next() -> void:
	var data: Dictionary = Story.EPISODES[state.episode]
	for required in data.get("required",[]):
		if not seen(required):
			say("Сначала выключу будильник." if state.episode == "alex_room" else "Позавтракаю и выключу чайник." if state.episode == "alex_kitchen" else "Сначала пообедаю и посмотрю сообщение." if state.episode == "alex_lunch" else "Нужно проверить исправление и отправить изменения.")
			return
	if data.has("game") and not seen("game"):
		say({"packing":"Сначала соберу сумку.","network":"Надо восстановить сборку.","verification":"Сначала проверю исправление.","coffee":"Сначала приготовлю кофе.","parcels":"Сначала проложу маршрут.","washing":"Сначала вымою посуду."}[data.game] if state.episode != "alex_lunch" else "Сперва разогрею обед.")
		return
	if state.episode == "alex_street" and state.dream == "coffee" and state.minigame_success and not state.event("coffee"):
		say("Я же ради этого торопился. Ещё успеваю зайти в кофейню.")
		return
	if state.episode == "alex_cafe" and not seen("cup"):
		say("Чуть не ушёл без кофе.")
		return
	if state.episode == "alex_office" and state.event("drawing") and not state.event("project"):
		say("Коллега ещё у окна. Спрошу, пока не ушёл.")
		return
	if state.episode == "mia_room" and not state.knows("drawings"):
		say("Блокнот на столе. Возьму с собой.")
		return
	if state.episode == "mia_shift":
		state.learn("drawings")
		if state.event("coffee") and not seen("cup"):
			interact("cup","@mia_cup")
			return
		if not state.event("coffee") and not seen("window"):
			mia_window_scene()
			return
	if state.episode in ["mia_evening","sam_evening"] and not seen("support"):
		say("Задержусь на минуту. Чай ещё горячий.")
		return
	if state.episode == "sam_room" and not state.knows("friend"):
		say("Телефон мигал. Посмотрю сообщение перед выходом.")
		return
	if state.episode == "sam_deliveries" and not seen("help"):
		say("Она всё ещё держит дверь плечом. Помогу.")
		return
	if state.episode == "sam_call" and not seen("call"):
		call_scene()
		autosave()
		return
	if data.next == "@end":
		state.learn(state.hero+"_day")
		state.learn("astral")
		state.normalize(state.trial)
		show_outcome()
	else:
		autosave()
		state.game_data = {}
		state.episode = data.next
		show_location()

func show_astral() -> void:
	state.current_screen = "astral"
	reset_view("astral","astral")
	header("Между пробуждениями")
	for i in range(7):
		var x = 36+i*172
		if i<3:
			var who: String = ["alex","mia","sam"][i]
			button(Story.NAMES[who],Rect2(x,435,160,47),func(): choose_hero(who),layer,true)
		elif i == 3 and state.canonical.contact:
			label_at("Незнакомый",Rect2(x+10,435,170,47),18,MUTED)
	button("Эпизоды",Rect2(930,618,245,48),show_replays)
	button("?",Rect2(1188,618,54,48),func(): dialogue([["",next_hint()]]))
	autosave()

func next_hint() -> String:
	if state.canonical.contact:
		return "У этого дня есть продолжение. Можно ещё раз вернуться к знакомым историям."
	if not state.knows("mia_day"):
		return "За окном кофейни кто-то смотрел вслед Алексу."
	if not state.knows("sam_day"):
		return "У Сэма сегодня был длинный маршрут. Не все остановки отмечены в заказах."
	if not state.canonical.coffee:
		return "Алексу может присниться кофейня. Останется найти время утром."
	if not state.knows("support"):
		return "Стоит увидеть вечер в кофейне, когда Алекс уже получил свой кофе."
	if not state.canonical.drawing:
		return "Вернитесь к смене Мии. Приготовьте кофе и нажмите «Отдать заказ Алексу». После смены закрепите результат дня."
	if not state.canonical.project:
		return "Как Алекс отреагировал на рисунок? В офисе ещё есть с кем поговорить."
	return "Выберите Сэма или откройте «Эпизоды → Сэм → Один звонок». Разговор начнётся сам. После него закрепите новый результат дня."

func choose_hero(who: String, target: String = "") -> void:
	var start: String = Story.STARTS[who] if target.is_empty() else target
	var choices = Story.dreams(who,state)
	var selected: String = choices.back().id
	var signature = "day_"+who+"_"+selected+"_"+str(state.canonical.coffee)+"_"+str(state.canonical.drawing)+"_"+str(state.canonical.project)
	var fresh = not state.knows(signature) or (who == "mia" and state.canonical.coffee and state.knows("support") and not state.canonical.drawing)
	var overlay = modal("Начать день — "+Story.NAMES[who]+"?", "Кажется, меня ждёт что-то новое" if fresh else "Кажется, я это уже видел")
	button("Начать",Rect2(40,195,220,48),func():
		state.learn(signature)
		state.begin(who,start,selected)
		for key in state.seen_objects.keys():
			var id: String = str(key).get_slice(":",0)
			if Story.EPISODES.get(id,{}).get("hero") == who:
				state.seen_objects.erase(key)
		show_location(),overlay,true)
	button("Отмена",Rect2(280,195,220,48),func(): overlay.queue_free(),overlay)

func show_replays() -> void:
	reset_view("replays","dream")
	header("Эпизоды")
	var row = 0
	for who in ["alex","mia","sam"]:
		var col = 0
		label_at(Story.NAMES[who],Rect2(42,112+row*163,1160,35),25,ACCENT)
		for id in Story.EPISODES:
			var data: Dictionary = Story.EPISODES[id]
			if data.hero != who or not state.visited.get(id,false):
				continue
			var episode_id: String = id
			button(data.title,Rect2(42+(col%5)*244,155+row*174+(col/5)*65,228,58),func(): choose_hero(who,episode_id))
			col += 1
		row += 1
	button("Назад в астрал",Rect2(42,641,270,48),show_astral)

func show_outcome() -> void:
	state.current_screen = "outcome"
	reset_view("outcome","dream")
	var changes = state.changes()
	var comparison = state.replay and not changes.is_empty()
	header("След этого дня" if comparison else "")
	label_at("Сохранить изменения?" if comparison else "День завершён",Rect2(100,130,1100,70),44)
	var names = {"coffee":"Визит в кофейню", "drawing":"Рисунок на стакане", "project":"Разговор о проекте", "contact":"Новая встреча"}
	if comparison:
		for i in range(changes.size()):
			var key: String = changes[i]
			panel(Rect2(104,238+i*62,1000,50))
			label_at("●" if state.trial[key] else "○",Rect2(125,245+i*62,40,36),24,ACCENT if state.trial[key] else MUTED)
			label_at(names[key],Rect2(175,245+i*62,900,36),25)
		button("Сохранить",Rect2(104,578,320,58),func(): finish_run(true),layer,true)
		button("Оставить прежний",Rect2(450,578,340,58),func(): finish_run(false))
	else:
		label_at(Story.NAMES[state.hero]+"  /  "+Progress.DATE,Rect2(104,238,1000,45),25,MUTED)
		button("Дальше",Rect2(104,578,320,58),func(): finish_run(true),layer,true)
	autosave()

func finish_run(accept: bool) -> void:
	state.finish(accept)
	if state.canonical.contact and not state.knows("ending_seen"):
		show_ending()
	else:
		show_astral()

func show_ending() -> void:
	state.current_screen = "ending"
	reset_view("ending","astral")
	label_at("Сколько ещё историй я не знаю?",Rect2(165,120,1050,80),40)
	art.fourth_revealed = true
	art.queue_redraw()
	label_at("КОНЕЦ ПЕРВОЙ ГЛАВЫ",Rect2(390,490,750,50),27,ACCENT)
	label_at("Продолжение следует",Rect2(470,551,650,40),22,MUTED)
	button("Вернуться в астрал",Rect2(440,624,400,54),func():
		state.learn("ending_seen")
		show_astral(),layer,true)
	autosave()

func show_minigame(_resume: bool = false) -> void:
	if seen("game"):
		return
	var kind: String = Story.EPISODES[state.episode].get("game","packing")
	if state.game_archive.has(state.episode):
		state.game_data = state.game_archive[state.episode].duplicate(true)
	if state.game_data.get("layout") != 2 or state.game_data.get("kind") != kind or (kind == "verification" and not state.game_data.has("missing_found")) or (kind == "packing" and state.dream == "coffee" and state.game_data.get("placements",[]).size() != 5):
		var remaining: float = float(state.game_data.get("remaining",35.0))
		state.game_data = PuzzleRules.create(kind,randi_range(0,2),state.hero == "alex" and (state.replay or state.dream == "coffee"))
		state.game_data.remaining = remaining
	state.current_screen = "minigame"
	reset_view("minigame",Story.EPISODES[state.episode].art)
	if state.episode == "alex_lunch": state.game_data["appliance"] = "microwave"
	clock = float(state.game_data.remaining)
	header("Разогреть обед" if state.episode == "alex_lunch" else {"packing":"Сборы","network":"Локальная сборка","verification":"Проверка исправления","coffee":"Заказ № 1","parcels":"Маршрут","washing":"Посуда"}[kind])
	puzzle = Puzzle.new()
	puzzle.position = Vector2(0,80)
	puzzle.size = Vector2(1280,555)
	puzzle.data = state.game_data
	art.board_art = {"packing":"packing_playfield","network":"computer_playfield","verification":"computer_playfield","coffee":"coffee_station_playfield","parcels":"delivery_map_pixel","washing":""}[kind]
	if state.episode == "alex_lunch": art.board_art = "microwave_playfield"
	art.queue_redraw()
	layer.add_child(puzzle)
	puzzle.changed.connect(autosave)
	puzzle.solved.connect(func():
		busy = true
		get_tree().create_timer(0.4).timeout.connect(func():
			if screen == "minigame":
				finish_minigame(true)))
	button("←",Rect2(35,650,64,44),func():
		puzzle.suspend()
		show_location(false))
	panel(Rect2(113,648,962,46),layer,Color(0.10,0.10,0.14,0.92))
	label_at(puzzle.instruction(),Rect2(128,649,930,44),17,CREAM)
	if PuzzleRules.complete(state.game_data):
		finish_minigame(true)
	else:
		autosave()

func finish_minigame(success: bool) -> void:
	var kind: String = state.game_data.get("kind","packing")
	state.minigame_success = success if kind == "packing" else state.minigame_success
	mark_object("game")
	state.game_archive.erase(state.episode)
	state.game_data = {}
	show_location(false)
	if kind == "packing":
		dialogue([[Story.NAMES[state.hero],"Всё на месте. Даже время осталось." if success else "Пока искал зарядку, время вышло. Значит, в другой раз." ]])
	else:
		dialogue([[Story.NAMES[state.hero],{"network":"Сборка прошла. Теперь можно отправить изменения.","verification":"Нашёл пропавшую заявку и дубликат. Приложу оба номера к исправлению.","coffee":("Обед готов." if state.episode == "alex_lunch" else "Кофе готов." if state.episode == "alex_kitchen" else "Можно отдать заказ."),"washing":"Теперь можно закрываться.","parcels":"Так успею до закрытия. И через восьмой дом по пути."}[kind]]])
	autosave()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and screen not in ["menu","prologue"]:
			if is_instance_valid(pause_panel):
				close_pause()
			else:
				open_pause()
		elif event.keycode in [KEY_SPACE,KEY_ENTER] and is_instance_valid(dialog_panel) and not is_instance_valid(pause_panel):
			advance_dialogue()
