extends Control

const Progress = preload("res://scripts/progress.gd")
const Story = preload("res://scripts/story.gd")
const Art = preload("res://scripts/room_art.gd")
const BG = Color("20232e")
const CREAM = Color("eee0c7")
const MUTED = Color("a8a5a8")
const ACCENT = Color("dbb184")
var state: ReutineProgress = Progress.new()
var layer: Control
var art: ReutineRoomArt
var tooltip: Label
var timer_label: Label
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
var click_player: AudioStreamPlayer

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
	item.size = rect.size
	item.add_theme_font_size_override("font_size", size_value)
	item.add_theme_color_override("font_color", color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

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
	timer_label = null
	dialog_panel = null
	pause_panel = null
	notification = null
	art = Art.new()
	art.location = location
	art.person = state.hero
	art.night = state.episode.ends_with("home") or state.episode.ends_with("evening") or state.episode == "sam_call"
	art.ink = state.event("drawing")
	art.fourth_revealed = bool(state.canonical.contact)
	art.visitor = "alex" if state.episode == "mia_shift" else "sam" if state.episode == "mia_evening" else "mia"
	art.size = Vector2(1280,720)
	layer.add_child(art)

func header(title: String, subtitle: String = "") -> void:
	panel(Rect2(0,0,1280,68),layer,Color("1b1f2a"))
	label_at("Re:utine",Rect2(28,12,175,40),27,ACCENT)
	label_at(title,Rect2(215,12,560,28),21)
	if not subtitle.is_empty():
		label_at(subtitle,Rect2(215,40,630,22),13,MUTED)
	button("Сохранить",Rect2(907,15,155,38),save_now)
	button("Меню",Rect2(1080,15,170,38),open_pause)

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
	label_at("Re:utine",Rect2(90,145,700,110),86,CREAM)
	label_at("ГЛАВА I  /  ЕЩЁ ОДНО УТРО",Rect2(98,275,700,40),19,ACCENT)
	label_at("Знакомые улицы. Чужие окна.\nОдин день, который никак не заканчивается.",Rect2(98,336,660,95),25,MUTED)
	var saved = FileAccess.file_exists(Progress.SAVE_PATH) or FileAccess.file_exists(Progress.BACKUP_PATH)
	if saved:
		button("Продолжить",Rect2(98,477,280,54),continue_game,layer,true)
	button("Новая история",Rect2(98,545 if saved else 477,280,54),confirm_new if saved else new_game)
	button("Выйти",Rect2(98,612 if saved else 545,280,48),func(): get_tree().quit())
	label_at("Сюжетный point-and-click • рабочий прототип\nНаведение — найти предмет. Клик — рассмотреть или действовать.",Rect2(760,570,430,90),17,MUTED)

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
	label_at("Ещё одно утро",Rect2(300,270,760,95),57)
	label_at("17 октября  /  07:10",Rect2(470,382,500,40),23,ACCENT)
	button("Выключить будильник",Rect2(440,505,400,55),func(): show_location(),layer,true)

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
	pause_panel = modal("Небольшая пауза", "Таймер сборов остановлен. Продолжение вернёт вас к текущей сцене.")
	button("Продолжить",Rect2(40,165,460,45),close_pause,pause_panel,true)
	button("Сохранить игру",Rect2(40,220,220,45),save_now,pause_panel)
	button("Главное меню",Rect2(280,220,220,45),func():
		save_now()
		show_menu(),pause_panel)
	button("Звуки интерфейса: " + ("вкл." if state.sound_enabled else "выкл."),Rect2(40,275,460,40),func():
		state.sound_enabled = not state.sound_enabled
		close_pause()
		open_pause(),pause_panel)

func close_pause() -> void:
	if is_instance_valid(pause_panel):
		pause_panel.queue_free()
	pause_panel = null
	busy = is_instance_valid(dialog_panel)

func modal(title: String, text: String) -> Panel:
	var shade = Panel.new()
	shade.size = Vector2(1280,720)
	shade.add_theme_stylebox_override("panel",style(Color(0.04,0.06,0.1,0.85)))
	layer.add_child(shade)
	var item = panel(Rect2(370,190,540,330),shade,Color("262936"))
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
	panel(Rect2(0,555,1280,165),layer,Color("20232e"))
	label_at("ОСМОТРЕТЬСЯ",Rect2(35,578,540,24),14,ACCENT)
	tooltip = label_at("Наведите мышь на предмет. Подсветка покажет, что можно сделать.",Rect2(35,615,850,75),23)
	button("Подсветить предметы",Rect2(970,607,270,48),reveal_hotspots)
	for object_data in data.objects:
		make_hotspot(object_data)
	autosave()
	if with_intro:
		var lines: Array = data.intro.duplicate(true)
		if state.episode == "alex_room" and state.dream == "coffee":
			lines = [["Алекс","Мне снилась наша кофейня. Даже запах помню. Если быстро соберусь — зайду."], ["Алекс","Тридцати пяти секунд на сборы хватит. Наверное."]]
		if state.episode == "mia_room" and state.dream == "courage":
			lines.append(["Мия","Странный сон. Просто рисовала, и всё. Никто не смотрел через плечо."])
		if state.episode == "mia_shift" and state.event("coffee"):
			lines = [["Мия","Он сегодня зашёл. Маленький с молоком, как раньше."], ["Алекс","Доброе утро. На вынос, пожалуйста."], ["Мия","Сейчас сделаю."]]
		dialogue(lines)

func make_hotspot(data: Array) -> void:
	var r: Array = data[2]
	var item = Button.new()
	item.position = Vector2(r[0],r[1])
	item.size = Vector2(r[2],r[3])
	item.flat = true
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.tooltip_text = data[1]
	item.add_theme_stylebox_override("normal",style(Color.TRANSPARENT))
	item.add_theme_stylebox_override("hover",style(Color(0.95,0.8,0.6,0.10),ACCENT,2))
	item.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,ACCENT,2))
	item.pressed.connect(func():
		if not busy:
			click_sound()
			interact(data[0],data[3]))
	item.mouse_entered.connect(func():
		if is_instance_valid(tooltip):
			tooltip.text = data[1])
	layer.add_child(item)
	hotspots.append(item)

func reveal_hotspots() -> void:
	for h in hotspots:
		h.add_theme_stylebox_override("normal",style(Color(0.95,0.8,0.6,0.08),Color(0.9,0.75,0.55,0.6),1))
	var current = hotspots.duplicate()
	get_tree().create_timer(3).timeout.connect(func():
		for h in current:
			if is_instance_valid(h):
				h.add_theme_stylebox_override("normal",style(Color.TRANSPARENT)))

func dialogue(lines: Array, on_done: Callable = Callable()) -> void:
	dialog_queue = lines.duplicate(true)
	dialog_done = on_done
	busy = true
	advance_dialogue()

func advance_dialogue() -> void:
	if is_instance_valid(dialog_panel):
		remove_dialog()
	if dialog_queue.is_empty():
		busy = false
		if dialog_done.is_valid():
			var callback = dialog_done
			dialog_done = Callable()
			callback.call()
		return
	var entry: Array = dialog_queue.pop_front()
	dialog_panel = panel(Rect2(15,554,1250,154),layer,Color("252734"))
	label_at(str(entry[0]),Rect2(25,12,940,27),18,ACCENT,dialog_panel)
	label_at(str(entry[1]),Rect2(25,45,970,100),22,CREAM,dialog_panel)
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

func seen(key: String) -> bool:
	return bool(state.seen_objects.get(state.episode+":"+key,false))

func interact(key: String, action: String) -> void:
	if not action.begins_with("@"):
		mark_object(key)
		say(action)
		autosave()
		return
	match action:
		"@next": go_next()
		"@game": show_minigame()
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
			state.learn("drawings")
			mark_object("window")
			say("Сегодня он внутри. И всё равно смотрит на часы." if state.event("coffee") else "Опять прошёл мимо. У него лицо такое, будто он заранее опаздывает.\nМожно было бы нарисовать его на стакане. Если бы он зашёл.")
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
	if data.has("game") and not seen("game"):
		say("Сначала закончу здесь: " + {"packing":"нужно собрать вещи.","documents":"остались входящие документы.","coffee":"ждут заказ.","parcels":"посылки ещё не разобраны."}[data.game])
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
			say("Посетитель ещё ждёт свой стакан.")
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
		say("Контакт уже открыт. Не буду откладывать ещё на день.")
		return
	if data.next == "@end":
		state.learn(state.hero+"_day")
		state.learn("astral")
		state.normalize(state.trial)
		show_outcome()
	else:
		state.episode = data.next
		show_location()

func show_astral() -> void:
	state.current_screen = "astral"
	reset_view("astral","astral")
	header("Между пробуждениями", "Та же дата. Другие окна.")
	label_at("Сколько всего произошло, пока я смотрел в другую сторону?",Rect2(160,105,990,70),29)
	for i in range(7):
		var x = 36+i*172
		if i<3:
			var who: String = ["alex","mia","sam"][i]
			button(Story.NAMES[who],Rect2(x,435,160,47),func(): choose_hero(who),layer,true)
		else:
			label_at("Незнакомый" if i == 3 and state.canonical.contact else "· · ·",Rect2(x+10,435,170,47),18,MUTED)
	panel(Rect2(35,524,1210,161))
	label_at("Куда вернуться",Rect2(58,540,650,32),22,ACCENT)
	label_at(next_hint(),Rect2(58,584,780,85),21)
	button("Знакомые эпизоды",Rect2(930,588,285,50),show_replays)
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
		return "Мия помнит не этот вечер. Но ей может присниться другая линия на бумаге."
	if not state.canonical.project:
		return "Как Алекс отреагировал на рисунок? В офисе ещё есть с кем поговорить."
	return "Сэму знакомо это молчание в переписке. На этот раз можно обойтись без шутки."

func choose_hero(who: String, target: String = "") -> void:
	dream_hero = who
	replay_target = Story.STARTS[who] if target.is_empty() else target
	reset_view("dream","dream")
	header("Перед пробуждением",Story.NAMES[who]+"  •  "+Progress.DATE)
	label_at("Что останется от сна?",Rect2(85,125,1100,65),42)
	var choices = Story.dreams(who,state)
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		var y = 235+i*124
		panel(Rect2(85,y,1110,107))
		label_at(choice.title,Rect2(110,y+12,740,30),24,ACCENT)
		label_at(choice.text,Rect2(110,y+49,770,52),18)
		button("Проснуться",Rect2(935,y+26,230,51),func():
			state.begin(who,replay_target,choice.id)
			# Every run has its own interaction checklist, even when replaying an episode.
			for id in Story.EPISODES:
				if Story.EPISODES[id].hero == who:
					for obj in Story.EPISODES[id].objects:
						state.seen_objects.erase(id+":"+str(obj[0]))
					state.seen_objects.erase(id+":game")
			show_location(),layer,choice.id != "routine")
	button("Назад в астрал",Rect2(85,638,270,48),show_astral)
	if choices.size() == 1:
		label_at("Другие сны появятся, когда вы увидите больше этого дня.",Rect2(85,400,1000,60),22,MUTED)

func show_replays() -> void:
	reset_view("replays","dream")
	header("Знакомые эпизоды","Возврат сохраняет знания. Изменения событий вы подтвердите в конце дня.")
	var row = 0
	for who in ["alex","mia","sam"]:
		var col = 0
		label_at(Story.NAMES[who],Rect2(42,112+row*163,1160,35),25,ACCENT)
		for id in Story.EPISODES:
			var data: Dictionary = Story.EPISODES[id]
			if data.hero != who or not state.visited.get(id,false):
				continue
			var episode_id: String = id
			button(data.title,Rect2(42+col*244,163+row*163,228,60),func(): choose_hero(who,episode_id))
			col += 1
		row += 1
	button("Назад в астрал",Rect2(42,641,270,48),show_astral)

func show_outcome() -> void:
	state.current_screen = "outcome"
	reset_view("outcome","dream")
	header("След этого дня","Знания останутся с вами при любом выборе.")
	label_at("Оставить всё так?",Rect2(100,115,1100,70),44)
	var names = {"coffee":"Алекс заходит в кофейню", "drawing":"Мия рисует на стакане", "project":"Алекс рассказывает о своём проекте", "contact":"Сэм договаривается о встрече"}
	var changes = state.changes()
	var lines = ""
	for key in changes:
		lines += ("+  " if state.trial[key] else "−  ") + names[key] + "\n"
	if changes.is_empty():
		lines = "События остались прежними.\nУвиденное всё равно не пропадёт."
	label_at(lines,Rect2(104,225,1070,220),28)
	label_at("При изменении раннего события связанные поздние события будут пересчитаны.",Rect2(104,477,1030,65),19,MUTED)
	button("Сохранить этот вариант",Rect2(104,578,420,58),func(): finish_run(true),layer,true)
	button("Оставить прежний",Rect2(550,578,340,58),func(): finish_run(false))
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

func show_minigame(resume: bool = false) -> void:
	if not resume:
		var data: Dictionary = Story.EPISODES[state.episode]
		var kind: String = data.get("game","packing")
		state.game_data = {"kind":kind,"step":0,"picked":[],"remaining":35.0,"mistakes":0}
	state.current_screen = "minigame"
	reset_view("minigame",Story.EPISODES[state.episode].art)
	var kind: String = state.game_data.get("kind","packing")
	clock = float(state.game_data.get("remaining",35.0))
	header({"packing":"Собрать вещи","documents":"Входящие документы","coffee":"Заказ: маленький с молоком","parcels":"Посылки по маршруту"}[kind],"Миниигра  •  результат не отнимает возможность повторить")
	panel(Rect2(115,120,1050,535),layer,Color("252935"))
	if kind == "packing":
		packing_ui()
	else:
		sorting_ui(kind)
	autosave()

func packing_ui() -> void:
	label_at("Что взять с собой?",Rect2(150,146,950,45),31,ACCENT)
	label_at("Нужны ключи, пропуск и зарядка. Остальное можно оставить дома.",Rect2(150,207,950,60),22)
	var items = ["Ключи","Пропуск","Зарядка","Пульт","Старый чек","Зонт без ручки"]
	for i in range(items.size()):
		var item: String = items[i]
		var picked: bool = item in state.game_data.picked
		var b = button(("✓  " if picked else "")+item,Rect2(150+(i%3)*323,295+(i/3)*91,298,67),func(): packing_pick(item))
		b.disabled = picked
	if state.dream == "coffee":
		timer_label = label_at("Осталось: %02d сек." % ceili(clock),Rect2(150,516,650,45),29,ACCENT)
	else:
		label_at("Сегодня можно не торопиться.",Rect2(150,516,800,45),22,MUTED)
	button("Вернуться в комнату",Rect2(150,588,315,45),func(): show_location(false))

func packing_pick(item: String) -> void:
	if busy:
		return
	if item in ["Ключи","Пропуск","Зарядка"]:
		state.game_data.picked.append(item)
		state.game_data.remaining = clock
		if state.game_data.picked.size() == 3:
			finish_minigame(true)
		else:
			show_minigame(true)
	else:
		clock = maxf(0,clock-4)
		state.game_data.remaining = clock
		notify("Это останется дома." + (" −4 секунды" if state.dream == "coffee" else ""))

func sorting_ui(kind: String) -> void:
	var step: int = int(state.game_data.get("step",0))
	var questions: Array = game_questions(kind)
	if step >= questions.size():
		finish_minigame(true)
		return
	var q: Dictionary = questions[step]
	label_at("%s / %s" % [step+1,questions.size()],Rect2(150,144,900,40),19,ACCENT)
	label_at(q.title,Rect2(150,200,950,75),31)
	label_at(q.hint,Rect2(150,290,950,85),23,MUTED)
	var choices: Array = q.choices
	for i in range(choices.size()):
		var answer: int = i
		button(choices[i],Rect2(150+i*323,410,298,75),func(): answer_game(answer),layer,i == 0)
	button("Вернуться к сцене",Rect2(150,583,315,45),func(): show_location(false))
	label_at("Ошибку можно исправить. Заказ и сюжет не потеряются.",Rect2(150,514,950,45),19,MUTED)

func game_questions(kind: String) -> Array:
	match kind:
		"documents":
			return [
				{"title":"Договор с поставщиком","hint":"Подписан обеими сторонами. Срок действия — до конца года.","choices":["В работу","На подпись","В архив"],"answer":0},
				{"title":"Акт за прошлый год","hint":"Оплачен. Проверен. Все подписи на месте.","choices":["В работу","На подпись","В архив"],"answer":2},
				{"title":"Новая заявка","hint":"Расчёт приложен. Поле руководителя пока пустое.","choices":["В работу","На подпись","В архив"],"answer":1},
				{"title":"Счёт за текущий месяц","hint":"Согласован. До оплаты осталось три дня.","choices":["В работу","На подпись","В архив"],"answer":0}]
		"coffee":
			return [
				{"title":"Сначала — основа","hint":"Для маленького кофе с молоком нужна порция эспрессо.","choices":["Кофейные зёрна","Чай","Какао"],"answer":0},
				{"title":"Пропустить воду через кофе","hint":"Нужна небольшая порция, иначе в стакане не останется места.","choices":["30 мл воды","Полный стакан","Без воды"],"answer":0},
				{"title":"Теперь молоко","hint":"Посетитель просил мягкий вкус. Подогретое, с небольшим слоем пены.","choices":["Холодная вода","Тёплое молоко","Ещё кофе"],"answer":1}]
		"parcels":
			return [
				{"title":"Посылка: Дом 8, квартира 31","hint":"Маршрут начинается с домов 4–12. Это первая часть сумки.","choices":["Первый отсек","Второй отсек","Третий отсек"],"answer":0},
				{"title":"Пакет: Дом 27, квартира 5","hint":"Дома 20–30 — после обеда. Их кладём во второй отсек.","choices":["Первый отсек","Второй отсек","Третий отсек"],"answer":1},
				{"title":"Коробка: Дом 42, квартира 9","hint":"Дальние дома, от 40 и выше, — конец маршрута.","choices":["Первый отсек","Второй отсек","Третий отсек"],"answer":2}]
	return []

func answer_game(answer: int) -> void:
	if busy:
		return
	var questions = game_questions(state.game_data.kind)
	var step: int = int(state.game_data.step)
	if answer == questions[step].answer:
		state.game_data.step = step+1
		show_minigame(true)
	else:
		state.game_data.mistakes = int(state.game_data.mistakes)+1
		notify("Проверю ещё раз. Подсказка — на карточке.")

func finish_minigame(success: bool) -> void:
	var kind: String = state.game_data.get("kind","packing")
	state.minigame_success = success if kind == "packing" else state.minigame_success
	mark_object("game")
	state.game_data = {}
	show_location(false)
	if kind == "packing":
		dialogue([[Story.NAMES[state.hero],"Всё на месте. Даже время осталось." if success else "Пока искал зарядку, время вышло. Значит, в другой раз." ]])
	else:
		dialogue([[Story.NAMES[state.hero],{"documents":"Готово. До обеда ещё далеко, а папка уже пустая.","coffee":"Осталось отдать стакан. Осторожно, горячий.","parcels":"Теперь хотя бы не придётся искать коробки под дождём."}[kind]]])
	autosave()

func _process(delta: float) -> void:
	if screen != "minigame" or busy or state.game_data.get("kind") != "packing" or state.dream != "coffee":
		return
	clock = maxf(0,clock-delta)
	state.game_data.remaining = clock
	if is_instance_valid(timer_label):
		timer_label.text = "Осталось: %02d сек." % ceili(clock)
	if clock <= 0:
		finish_minigame(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and screen not in ["menu","prologue"]:
			if is_instance_valid(pause_panel):
				close_pause()
			else:
				open_pause()
		elif event.keycode in [KEY_SPACE,KEY_ENTER] and is_instance_valid(dialog_panel) and not is_instance_valid(pause_panel):
			advance_dialogue()
