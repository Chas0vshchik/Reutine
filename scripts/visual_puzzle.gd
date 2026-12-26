class_name ReutineVisualPuzzle
extends Control

signal changed
signal solved
const Rules = preload("res://scripts/puzzle_rules.gd")
const INK = Color("eee0c7")
const GOLD = Color("dbb184")
const GREEN = Color("91c6aa")
const RED = Color("cf847f")
const ITEM_COLORS = [Color("d4ad72"),Color("92b5b4"),Color("aa9ac6")]
const TRAY = [Vector2(160,170),Vector2(410,170),Vector2(410,410)]
const BAG = Vector2(680,185)
const TILE = 66
const NETWORK = Vector2(440,93)
const WIRE_TILE = 92
const MAP = Vector2(360,125)
const MAP_STEP = Vector2(125,94)
var data: Dictionary
var active: bool = true
var finished: bool = false
var selected_item: int = -1
var dragging: int = -1
var drag_turns: int = 0
var drag_offset = Vector2.ZERO
var pointer = Vector2.ZERO
var tracing: bool = false
var pouring: bool = false
var elapsed: float = 0
var feedback: float = 0
var hover_cell: int = -1
var font: Font = ThemeDB.fallback_font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW

func box(rect: Rect2, color: Color, edge: Color = Color.TRANSPARENT, width: int = 0, radius: int = 8) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func word(at: Vector2, value: String, size_value: int = 18, color: Color = INK) -> void:
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_value,color)

func stroke(a: Vector2, b: Vector2, color: Color, width: float = 3) -> void:
	draw_line(a,b,color,width,true)

func instruction() -> String:
	match data.kind:
		"packing": return "Выберите вещь · «Повернуть» меняет её положение · перетащите в сумку"
		"network": return "Соедините вход с выходом · лишние модули можно не использовать"
		"coffee": return "Удерживайте нагрев до отметки · затем догрейте" if data.get("appliance") == "microwave" else "Удерживайте подачу · отпустите на отметке"
		"parcels": return "Проведите маршрут через три доставки до кофейни · назад — отменить шаг"
	return ""

func _draw() -> void:
	if data.is_empty():
		return
	box(Rect2(90,35,1100,510),Color("252a35"),Color("504c54"))
	match data.kind:
		"packing": draw_packing()
		"network": draw_network()
		"coffee":
			if data.get("appliance") == "microwave": draw_microwave()
			else: draw_coffee()
		"parcels": draw_map()

func draw_packing() -> void:
	word(Vector2(180,105),"НА СТОЛЕ",15,GOLD)
	word(Vector2(680,105),"СУМКА",15,GOLD)
	box(Rect2(BAG-Vector2(18,18),Vector2(5*TILE+36,3*TILE+36)),Color("594b48"),Color("927c65"),2,18)
	draw_arc(BAG+Vector2(165,-24),67,PI,TAU,32,Color("927c65"),9,true)
	for y in range(3):
		for x in range(5):
			var r = Rect2(BAG+Vector2(x,y)*TILE,Vector2.ONE*(TILE-3))
			box(r,Color("38373e"),Color("5b5352"),1,4)
			if [x,y] in Rules.BLOCKED:
				box(r,Color("63554e"),Color("84705f"),1,4)
				stroke(r.position+Vector2(12,12),r.end-Vector2(12,12),Color("8c7661"),3)
	for item in range(3):
		if item == dragging:
			continue
		var at = item_position(item)
		draw_piece(item,at,int(data.turns[item]))
		if data.placements[item] == null:
			word(at+Vector2(0,-14),["Ключи","Пропуск","Зарядка"][item],17)
	if dragging>=0:
		var at = pointer-drag_offset
		var grid = Vector2i(((at-BAG)/TILE+Vector2(0.5,0.5)).floor())
		var valid = Rules.can_place(data,dragging,grid,drag_turns)
		if Rect2(BAG-Vector2(40,40),Vector2(410,280)).has_point(pointer):
			for cell in Rules.cells(dragging,drag_turns,int(data.get("variant",0))):
				box(Rect2(BAG+(Vector2(grid)+Vector2(cell[0],cell[1]))*TILE,Vector2.ONE*(TILE-3)),Color(0.5,0.8,0.65,0.28) if valid else Color(0.8,0.4,0.4,0.3),GREEN if valid else RED,2,4)
		draw_piece(dragging,at,drag_turns,0.85)
	box(Rect2(1030,420,135,52),Color("393d49"),GOLD if selected_item>=0 else Color("535663"),1)
	word(Vector2(1040,452),"Повернуть",18,GOLD)
	for i in range(3):
		draw_circle(Vector2(785+i*32,460),6,GREEN if data.placements[i]!=null else Color("535663"))

func item_position(item: int) -> Vector2:
	if data.placements[item] == null:
		var shape = Rules.cells(item,int(data.turns[item]),int(data.get("variant",0)))
		var width = 1
		var height = 1
		for cell in shape:
			width = maxi(width,cell[0]+1)
			height = maxi(height,cell[1]+1)
		return Vector2(clampf(TRAY[item].x,130,625-width*TILE),clampf(TRAY[item].y,170,530-height*TILE))
	return BAG+Vector2(data.placements[item][0],data.placements[item][1])*TILE

func draw_piece(item: int, at: Vector2, turns: int, opacity: float = 1) -> void:
	var color: Color = ITEM_COLORS[item]
	color.a = opacity
	var cells = Rules.cells(item,turns,int(data.get("variant",0)))
	for cell in cells:
		var pos = at+Vector2(cell[0],cell[1])*TILE
		box(Rect2(pos+Vector2(1,1),Vector2.ONE*(TILE-5)),color,GOLD if item == selected_item else Color(1,1,1,0.2),3 if item == selected_item else 1,7)
	var center = at+Vector2(cells[0][0]+0.5,cells[0][1]+0.5)*TILE
	if item == 0:
		draw_arc(center,12,0,TAU,24,Color("65533e"),4,true)
		stroke(center+Vector2(10,4),center+Vector2(23,18),Color("65533e"),4)
	elif item == 1:
		draw_circle(center+Vector2(0,-5),8,Color("415f67"))
		stroke(center+Vector2(-12,14),center+Vector2(12,14),Color("415f67"),5)
	else:
		box(Rect2(center-Vector2(10,13),Vector2(20,25)),Color("574e71"),Color.TRANSPARENT,0,3)
		stroke(center+Vector2(-5,-13),center+Vector2(-5,-23),Color("574e71"),3)
		stroke(center+Vector2(5,-13),center+Vector2(5,-23),Color("574e71"),3)

func draw_network() -> void:
	var powered = Rules.powered(data)
	word(Vector2(150,129),"LOCAL / BUILD",18,GOLD)
	word(Vector2(150,170),"●  Вход",19,GREEN)
	word(Vector2(150,212),"○  Сборка",19,GREEN if Rules.complete(data) else INK)
	for i in range(16):
		box(Rect2(155+(i%4)*28,275+(i/4)*28,17,17),GREEN if i in powered else Color("454b58"),Color.TRANSPARENT,0,3)
	stroke(NETWORK+Vector2(-45,46),NETWORK+Vector2(0,46),GREEN,7)
	for index in range(16):
		var origin = NETWORK+Vector2(index%4,index/4)*WIRE_TILE
		var color = GREEN if index in powered else Color("7e8595")
		box(Rect2(origin+Vector2(3,3),Vector2.ONE*(WIRE_TILE-6)),Color("303644"),GOLD if index == hover_cell else Color("4d5361"),2,10)
		var center = origin+Vector2.ONE*WIRE_TILE/2
		for d in range(4):
			if (int(data.board[index]) & (1<<d)) != 0:
				stroke(center,center+Vector2(Rules.DIRECTIONS[d])*WIRE_TILE/2,color,7)
		draw_circle(center,9,Color("252a35"))
		draw_arc(center,8,0,TAU,20,color,2,true)
	if int(data.get("variant",0))%2:
		stroke(NETWORK+Vector2(4*WIRE_TILE,46),NETWORK+Vector2(4*WIRE_TILE+25,46),GREEN if Rules.complete(data) else Color("7e8595"),7)
	else:
		stroke(NETWORK+Vector2(46,4*WIRE_TILE),NETWORK+Vector2(46,4*WIRE_TILE+25),GREEN if Rules.complete(data) else Color("7e8595"),7)
	word(Vector2(905,280),"↻",42,GOLD)
	word(Vector2(900,320),"Клик",17)

func draw_cup(at: Vector2, espresso: float, total: float, sample: bool = false) -> void:
	var cup_size = Vector2(125,240)
	box(Rect2(at,cup_size),Color("303644"),Color("b8aaa1"),3,9)
	var fill_bottom = at.y+232
	if total>0:
		box(Rect2(at.x+8,fill_bottom-total*220,109,total*220),Color("d2ad85"),Color.TRANSPARENT,0,3)
	if espresso>0:
		box(Rect2(at.x+8,fill_bottom-espresso*220,109,espresso*220),Color("765446"),Color.TRANSPARENT,0,3)
	for target in [0.28,0.86]:
		var y = fill_bottom-target*220
		stroke(Vector2(at.x-12,y),Vector2(at.x+137,y),Color(0.8,0.8,0.75,0.35),1)
	if not sample:
		var target: float = 0.28 if int(data.stage)==0 else 0.86
		var y = fill_bottom-target*220
		box(Rect2(at.x-4,y-10,133,20),Color(0.5,0.8,0.65,0.12),RED if data.overflow else GREEN,1,2)
		if pouring:
			stroke(at+Vector2(62,-55),Vector2(at.x+62,fill_bottom-total*220),Color("805f48") if int(data.stage)==0 else Color("ddc9aa"),7)

func draw_coffee() -> void:
	word(Vector2(285,115),"ЗАКАЗ",15,GOLD)
	word(Vector2(285,148),"Маленький с молоком",20)
	draw_cup(Vector2(325,205),0.28,0.86,true)
	word(Vector2(700,148),"ВАША ЧАШКА",15,GOLD)
	draw_cup(Vector2(720,205),float(data.espresso) if int(data.stage)>0 else float(data.fill),float(data.fill))
	for i in range(2):
		var r = Rect2(560+i*340,65,160,91)
		var selected = int(data.stage)==i and not data.overflow
		box(r,Color("3a3f49"),GREEN if selected else Color("535562"),2)
		if i == 0:
			draw_arc(r.get_center()-Vector2(0,6),17,0,TAU,28,Color("b38c69"),3,true)
			stroke(r.get_center()+Vector2(-10,6),r.get_center()+Vector2(9,-15),Color("b38c69"),2)
		else:
			box(Rect2(r.get_center()-Vector2(15,26),Vector2(30,36)),Color("d4c6ae"),Color.TRANSPARENT,0,4)
		word(r.position+Vector2(30,76),"Эспрессо" if i==0 else "Молоко",17,INK if selected else Color("888998"))
	box(Rect2(906,376,160,53),Color("393541"),RED if data.overflow else Color("5a5360"),1)
	word(Vector2(928,410),"↺  Заново",20,RED if data.overflow else INK)
	if data.overflow:
		word(Vector2(705,487),"Перелито",18,RED)

func draw_microwave() -> void:
	box(Rect2(255,155,650,300),Color("a0a5aa"),Color("c3c6c7"),2,18)
	box(Rect2(280,180,425,245),Color("252d38"),Color("585f69"),3)
	box(Rect2(365,320,245,65),Color("c1bba7"),Color("ded4b9"),2,13)
	for i in range(8):
		draw_circle(Vector2(387+i*28,332),12,Color("9a9d67"))
	var fill = float(data.fill)
	box(Rect2(748,205,32,180),Color("343b46"))
	box(Rect2(751,382-fill*160,26,fill*160),RED if data.overflow else GOLD)
	for target in [0.28,0.86]:
		stroke(Vector2(735,382-target*160),Vector2(795,382-target*160),GREEN,3)
	for i in range(2):
		box(Rect2(560+i*340,65,160,91),Color("3a3f49"),GREEN if int(data.stage)==i else Color("535562"),2)
		word(Vector2(578+i*340,118),"Нагрев" if i == 0 else "Догреть",23)
	box(Rect2(906,376,160,53),Color("393541"),RED if data.overflow else Color("5a5360"),1)
	word(Vector2(928,410),"Заново",20)

func map_pos(point: Array) -> Vector2:
	return MAP+Vector2(point[0],point[1])*MAP_STEP

func draw_map() -> void:
	for y in range(4):
		for x in range(5):
			var a = [x,y]
			for d in [[1,0],[0,1]]:
				var b = [x+d[0],y+d[1]]
				if b[0]>4 or b[1]>3:
					continue
				var middle = (map_pos(a)+map_pos(b))/2
				stroke(map_pos(a),map_pos(b),Color("434c59"),12)
				if not Rules.road_open(a,b,int(data.get("variant",0))):
					stroke(middle-Vector2(9,9),middle+Vector2(9,9),RED,5)
					stroke(middle+Vector2(-9,9),middle+Vector2(9,-9),RED,5)
	for i in range(1,data.path.size()):
		stroke(map_pos(data.path[i-1]),map_pos(data.path[i]),GOLD,6)
	for y in range(4):
		for x in range(5):
			var point = [x,y]
			var pos = map_pos(point)
			draw_circle(pos,9,Color("6e7885"))
			if point in Rules.STOPS:
				var color = GREEN if point in data.path else GOLD
				box(Rect2(pos-Vector2(21,21),Vector2(42,42)),Color("303644"),color,2)
				stroke(pos+Vector2(-14,-4),pos+Vector2(14,-4),color,2)
				stroke(pos+Vector2(0,-17),pos+Vector2(0,17),color,2)
			elif point == [0,2]:
				draw_arc(pos,18,0,TAU,32,GREEN,3,true)
				word(pos+Vector2(-90,7),"Старт",17,GREEN)
			elif point == [2,3]:
				box(Rect2(pos-Vector2(24,22),Vector2(48,44)),Color("303644"),GOLD,2)
				word(pos+Vector2(-10,7),"☕",22,GOLD)
				word(pos+Vector2(-30,47),"Пауза",17,GOLD)
	draw_circle(map_pos(data.path.back()),9,INK)
	word(Vector2(975,150),"МАРШРУТ",15,GOLD)
	for i in range(Rules.ROUTE_LIMIT):
		box(Rect2(982,180+i*19,42,12),GOLD if i<data.path.size()-1 else Color("414754"),Color.TRANSPARENT,0,3)
	for i in range(3):
		draw_circle(Vector2(175,235+i*55),8,GREEN if Rules.STOPS[i] in data.path else Color("515865"))
		word(Vector2(197,241+i*55),["Дом 8","Дом 27","Дом 42"][i],19)
	box(Rect2(970,460,100,45),Color("393d49"),Color("565764"),1)
	word(Vector2(996,491),"↶",28)

func _gui_input(event: InputEvent) -> void:
	if not active or finished:
		return
	if event is InputEventMouse:
		pointer = event.position
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press()
			else:
				release()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if data.kind == "packing" and dragging>=0:
				drag_turns = posmod(drag_turns+1,4)
				drag_offset = Vector2.ONE*TILE/2
			elif data.kind == "parcels":
				undo_route()
	if event is InputEventMouseMotion:
		if data.kind == "network":
			hover_cell = network_cell(pointer)
		if tracing:
			trace_at(pointer)
	queue_redraw()

func press() -> void:
	match data.kind:
		"packing":
			if Rect2(1030,420,135,52).has_point(pointer):
				rotate_selected()
				return
			if dragging>=0 and Rect2(1060,248,65,65).has_point(pointer):
				drag_turns = posmod(drag_turns+1,4)
				drag_offset = Vector2.ONE*TILE/2
				return
			for item in range(2,-1,-1):
				var origin = item_position(item)
				for cell in Rules.cells(item,int(data.turns[item]),int(data.get("variant",0))):
					if Rect2(origin+Vector2(cell[0],cell[1])*TILE,Vector2.ONE*TILE).has_point(pointer):
						selected_item = item
						dragging = item
						drag_turns = int(data.turns[item])
						drag_offset = pointer-origin
						return
		"network":
			var cell = network_cell(pointer)
			if cell>=0:
				data.board[cell] = Rules.rotate_mask(int(data.board[cell]))
				update_state()
		"coffee":
			if Rect2(906,376,160,53).has_point(pointer):
				data.stage = 0
				data.fill = 0.0
				data.espresso = 0.0
				data.overflow = false
				update_state()
			elif not data.overflow and Rect2(560+int(data.stage)*340,65,160,91).has_point(pointer):
				pouring = true
		"parcels":
			if Rect2(970,460,100,45).has_point(pointer):
				undo_route()
			elif pointer.distance_to(map_pos(data.path.back()))<28:
				tracing = true

func release() -> void:
	if dragging>=0:
		var at = pointer-drag_offset
		var cell = Vector2i(((at-BAG)/TILE+Vector2(0.5,0.5)).floor())
		if not Rules.place(data,dragging,cell,drag_turns):
			feedback = 0.5
		else:
			update_state()
		dragging = -1
	if pouring:
		pouring = false
		Rules.release_pour(data)
		update_state()
	tracing = false
	queue_redraw()

func rotate_selected() -> void:
	if selected_item<0:
		return
	# Return a packed item to the table before rotating, so no collision is possible.
	data.placements[selected_item] = null
	data.turns[selected_item] = posmod(int(data.turns[selected_item])+1,4)
	dragging = -1
	update_state()

func network_cell(at: Vector2) -> int:
	if not Rect2(NETWORK,Vector2.ONE*WIRE_TILE*4).has_point(at):
		return -1
	var cell = Vector2i((at-NETWORK)/WIRE_TILE)
	return cell.y*4+cell.x

func trace_at(at: Vector2) -> void:
	var cell = Vector2i(((at-MAP)/MAP_STEP+Vector2.ONE*0.5).floor())
	var point = [cell.x,cell.y]
	if at.distance_to(map_pos(point))<32 and point != data.path.back():
		if Rules.route_to(data,point):
			update_state()
		else:
			feedback = 0.4

func undo_route() -> void:
	if data.path.size()>1:
		data.path.pop_back()
		update_state()

func update_state() -> void:
	changed.emit()
	queue_redraw()
	if Rules.complete(data) and not finished:
		finished = true
		active = false
		solved.emit()

func suspend() -> void:
	active = false
	dragging = -1
	tracing = false
	pouring = false
	queue_redraw()

func _process(delta: float) -> void:
	if not active or finished:
		return
	elapsed += delta
	if feedback>0:
		feedback -= delta
		queue_redraw()
	if pouring:
		Rules.pour(data,delta*(0.15+0.02*int(data.get("variant",0))+0.025*sin(elapsed*2)))
		if data.overflow:
			pouring = false
			changed.emit()
		queue_redraw()
