class_name ReutineVisualPuzzle
extends Control

signal changed
signal solved
const Rules = preload("res://scripts/puzzle_rules.gd")
const INK = Color("eee0c7")
const GOLD = Color("dbb184")
const GREEN = Color("91c6aa")
const RED = Color("cf847f")
const ITEM_COLORS = [Color("d4ad72"),Color("92b5b4"),Color("aa9ac6"),Color("a5af83"),Color("c68f79")]
const TRAY = [Vector2(160,170),Vector2(410,170),Vector2(410,410),Vector2(150,375),Vector2(465,390)]
const BAG = Vector2(695,127)
const BAG_CELL = Vector2(92,84.3333)
const COFFEE_SWITCH = Rect2(430,105,95,58)
const MILK_PITCHER = Rect2(746,174,120,105)
const MICROWAVE_SWITCH = Rect2(959,332,74,40)
const TILE = 66
const NETWORK = Vector2(456,54)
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
var scrubbing: bool = false
var pouring: bool = false
var elapsed: float = 0
var feedback: float = 0
var hover_cell: int = -1
var font: Font = ThemeDB.fallback_font

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		"washing": return "Зажмите левую кнопку и проведите губкой по пятнам"
		"packing": return "Перетащите вещи в сумку · правый клик по вещи поворачивает её"
		"verification": return "Слева отметьте пропавшую заявку. Справа нажмите на любой из двух дубликатов."
		"network": return "Соедините вход с выходом · лишние модули можно не использовать"
		"coffee": return "Нажмите кнопку нагрева и остановите его около 6 секунд" if data.get("appliance") == "microwave" else "Удерживайте кнопку кофемашины, затем молочник · отпускайте на отметках"
		"parcels": return "Проведите маршрут через три доставки до кофейни · назад — отменить шаг"
	return ""

func _draw() -> void:
	if data.is_empty():
		return
	
	match data.kind:
		"washing": draw_washing()
		"packing": draw_packing()
		"network": draw_network()
		"verification": draw_verification()
		"coffee":
			if data.get("appliance") == "microwave": draw_microwave()
			else: draw_coffee()
		"parcels": draw_map()

func bag_cell() -> Vector2:
	return BAG_CELL*Vector2(5,3)/Vector2(Rules.bag_size(data))

func tray_cell() -> float:
	return 48.0 if data.placements.size() == 5 else float(TILE)

func dish_spot(index: int) -> Vector2:
	var dish = index%3
	var offset = Vector2(26+(index/3)*14,0).rotated(index*2.39+int(data.variant)*0.7)
	return Vector2(355+dish*285,283)+offset

func draw_washing() -> void:
	box(Rect2(173,138,934,295),Color("414a55"),Color("93867f"),5,24)
	for dish in range(3):
		var center = Vector2(355+dish*285,283)
		draw_circle(center+Vector2(4,8),104,Color("272c37"))
		draw_circle(center,103,Color("c8b7a3"))
		draw_circle(center,85,Color("e3d4bd"))
	for index in range(Rules.dirt_count(data)):
		if index not in data.clean:
			draw_circle(dish_spot(index),17,Color("936b48"))
			draw_circle(dish_spot(index)+Vector2(10,4),9,Color("a37b50"))
	if scrubbing:
		box(Rect2(pointer-Vector2(19,12),Vector2(38,24)),Color("d2ad64"),Color("786245"),2,5)

func scrub() -> void:
	for index in range(Rules.dirt_count(data)):
		if index not in data.clean and pointer.distance_to(dish_spot(index)) < 23:
			data.clean.append(index)
			update_state()

func draw_tile(atlas: Texture2D, index: int, area: Rect2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect_region(atlas,area,Rect2(index*64,0,64,64),tint)

func draw_packing() -> void:
	var atlas = ReutineRoomArt.art_texture("minigames/packing_grid_tiles")
	for y in range(Rules.bag_size(data).y):
		for x in range(Rules.bag_size(data).x):
			var r = Rect2(BAG+Vector2(x,y)*bag_cell(),bag_cell()-Vector2(4,4))
			if atlas:
				draw_tile(atlas,1 if [x,y] in Rules.bag_blocked(data) else 0,r)
				continue
			box(r,Color(0.17,0.15,0.20,0.40),Color("5b5352"),1,4)
			if [x,y] in Rules.bag_blocked(data):
				box(r,Color("63554e"),Color("84705f"),1,4)
				stroke(r.position+Vector2(12,12),r.end-Vector2(12,12),Color("8c7661"),3)
	for item in range(data.placements.size()):
		if item == dragging:
			continue
		var at = item_position(item)
		draw_piece(item,at,int(data.turns[item]))
		if data.placements[item] == null:
			word(at+Vector2(0,-14),["Ключи","Пропуск","Зарядка","Блокнот","Зонт"][item],17)
	if dragging>=0:
		var at = pointer-drag_offset
		var grid = Vector2i(((at-BAG)/bag_cell()+Vector2(0.5,0.5)).floor())
		var valid = Rules.can_place(data,dragging,grid,drag_turns)
		if Rect2(BAG-Vector2(40,40),bag_cell()*Vector2(Rules.bag_size(data))+Vector2(80,80)).has_point(pointer):
			for cell in Rules.cells(dragging,drag_turns,int(data.get("variant",0))):
				box(Rect2(BAG+(Vector2(grid)+Vector2(cell[0],cell[1]))*bag_cell(),bag_cell()-Vector2(4,4)),Color(0.5,0.8,0.65,0.28) if valid else Color(0.8,0.4,0.4,0.3),GREEN if valid else RED,2,4)
		draw_piece(dragging,at,drag_turns,0.85)
	for i in range(data.placements.size()):
		draw_circle(Vector2(785+i*32,460),6,GREEN if data.placements[i]!=null else Color("535663"))

func item_position(item: int) -> Vector2:
	if data.placements[item] == null:
		var shape = Rules.cells(item,int(data.turns[item]),int(data.get("variant",0)))
		var width = 1
		var height = 1
		for cell in shape:
			width = maxi(width,cell[0]+1)
			height = maxi(height,cell[1]+1)
		if data.placements.size() == 5:
			return [Vector2(103,173),Vector2(281,173),Vector2(459,173),Vector2(164,365),Vector2(386,365)][item]
		return Vector2(clampf(TRAY[item].x,130,625-width*tray_cell()),clampf(TRAY[item].y,170,530-height*tray_cell()))
	return BAG+Vector2(data.placements[item][0],data.placements[item][1])*bag_cell()

func draw_piece(item: int, at: Vector2, turns: int, opacity: float = 1) -> void:
	var color: Color = ITEM_COLORS[item]
	color.a = opacity
	var cells = Rules.cells(item,turns,int(data.get("variant",0)))
	var step = bag_cell() if data.placements[item] != null and dragging != item else Vector2.ONE*tray_cell()
	var atlas = ReutineRoomArt.art_texture("minigames/packing_piece_tiles")
	if atlas:
		var grid_atlas = ReutineRoomArt.art_texture("minigames/packing_grid_tiles")
		for cell in cells:
			var area = Rect2(at+Vector2(cell[0],cell[1])*step+Vector2(1,1),step-Vector2(4,4))
			if cell == cells[0]:
				draw_tile(atlas,item,area,Color(1,1,1,opacity))
			else:
				box(area,Color(color,opacity*0.52),Color(color,opacity*0.85),1,0)
			if item == selected_item and grid_atlas:
				draw_tile(grid_atlas,2,area)
		return
	for cell in cells:
		var pos = at+Vector2(cell[0],cell[1])*step
		box(Rect2(pos+Vector2(1,1),step-Vector2(5,5)),color,GOLD if item == selected_item else Color(1,1,1,0.2),3 if item == selected_item else 1,7)
	var center = at+Vector2(cells[0][0]+0.5,cells[0][1]+0.5)*step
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
	var size = Rules.network_size(data)
	var tile = 368.0/size
	var half = tile/2
	var powered = Rules.powered(data)
	word(Vector2(150,129),"LOCAL / BUILD",18,GOLD)
	word(Vector2(150,170),"●  Вход",19,GREEN)
	word(Vector2(150,212),"○  Сборка",19,GREEN if Rules.complete(data) else INK)
	for i in range(data.board.size()):
		box(Rect2(155+(i%size)*28,275+(floori(float(i)/size))*28,17,17),GREEN if i in powered else Color("454b58"),Color.TRANSPARENT,0,3)
	stroke(NETWORK+Vector2(-45,half),NETWORK+Vector2(0,half),GREEN,7)
	for index in range(data.board.size()):
		var origin = NETWORK+Vector2(index%size,floori(float(index)/size))*tile
		var color = GREEN if index in powered else Color("7e8595")
		box(Rect2(origin+Vector2(3,3),Vector2.ONE*(tile-6)),Color("303644"),GOLD if index == hover_cell else Color("4d5361"),2,10)
		var center = origin+Vector2.ONE*tile/2
		for d in range(4):
			if (int(data.board[index]) & (1<<d)) != 0:
				stroke(center,center+Vector2(Rules.DIRECTIONS[d])*tile/2,color,7)
		draw_circle(center,9,Color("252a35"))
		draw_arc(center,8,0,TAU,20,color,2,true)
	if int(data.get("variant",0))%2:
		stroke(NETWORK+Vector2(size*tile,half),NETWORK+Vector2(size*tile+25,half),GREEN if Rules.complete(data) else Color("7e8595"),7)
	else:
		stroke(NETWORK+Vector2(half,size*tile),NETWORK+Vector2(half,size*tile+25),GREEN if Rules.complete(data) else Color("7e8595"),7)

func verification_row(column: int, row: int) -> Rect2:
	return Rect2(304+column*357,143+row*43,315,38)

func draw_verification() -> void:
	var scenario = Rules.verification_case(data)
	word(Vector2(304,85),"Сверка заявок",25,GOLD)
	for column in range(2):
		word(Vector2(304+column*357,127),["Ожидалось · найти пропавшую","Получилось · найти дубликат"][column],19)
		for row in range(scenario[column].size()):
			var area = verification_row(column,row)
			var number = scenario[column][row]
			var found: bool = data.missing_found if column == 0 else data.duplicate_found
			var marked: bool = found and number == scenario[column+2]
			box(area,Color("30453e") if marked else Color("303949"),GREEN if marked else GOLD if area.has_point(pointer) else Color("626a7a"),1)
			word(area.position+Vector2(16,25),"Заявка № "+str(number),20)
			if marked: word(area.position+Vector2(221,25),"Найдена" if column == 0 else "Повтор",16,GREEN)
	if feedback > 0:
		word(Vector2(304,432),"Сверьте номера. Порядок строк отличается.",18,RED)

func draw_cup(at: Vector2, espresso: float, total: float, sample: bool = false) -> void:
	var vessel = ReutineRoomArt.art_texture("minigames/brew_vessel_overlay")
	if not vessel: box(Rect2(at,Vector2(125,145)),Color(0.15,0.18,0.23,0.5),INK,1,9)
	var fill_bottom = at.y+134
	if total>0:
		box(Rect2(at.x+8,fill_bottom-total*112,109,total*112),Color("d2ad85"),Color.TRANSPARENT,0,3)
	if espresso>0:
		box(Rect2(at.x+8,fill_bottom-espresso*112,109,espresso*112),Color("765446"),Color.TRANSPARENT,0,3)
	if vessel: draw_texture_rect_region(vessel,Rect2(at,Vector2(125,145)),Rect2(274,340,706,634))
	for target in [Rules.recipe(data).x,Rules.recipe(data).y]:
		var y = fill_bottom-target*112
		stroke(Vector2(at.x-12,y),Vector2(at.x+137,y),Color(0.8,0.8,0.75,0.35),1)
	if not sample:
		var target: float = Rules.recipe(data).x if int(data.stage)==0 else Rules.recipe(data).y
		var y = fill_bottom-target*112
		box(Rect2(at.x-4,y-10,133,20),Color(0.5,0.8,0.65,0.12),RED if data.overflow else GREEN,1,2)
		if pouring:
			stroke(at+Vector2(62,-55),Vector2(at.x+62,fill_bottom-total*112),Color("805f48") if int(data.stage)==0 else Color("ddc9aa"),7)

func draw_coffee() -> void:
	var target = COFFEE_SWITCH if int(data.stage)==0 else MILK_PITCHER
	if not data.overflow:
		box(target,Color(0.95,0.8,0.6,0.18),Color("dbb184"),3)
	draw_cup(Vector2(520,305),float(data.espresso) if int(data.stage)>0 else float(data.fill),float(data.fill))
	if data.overflow:
		word(Vector2(475,580),"Перелито · нажмите на стакан, чтобы начать заново",18,INK)

func draw_microwave() -> void:
	var glow = ReutineRoomArt.art_texture("minigames/microwave_heat_overlay")
	if glow and pouring: draw_texture_rect(glow,Rect2(0,-80,1280,720),false,Color(1,1,1,0.85))
	var seconds = float(data.fill)*10.0
	word(Vector2(947,142),"%04.1f" % seconds,32,RED if data.overflow else GREEN)
	box(MICROWAVE_SWITCH,Color(1,0.8,0.45,0.1),GOLD if not pouring else GREEN,1,5)
	if data.overflow: word(Vector2(360,488),"Перегрели. Нажмите кнопку, чтобы повторить.",20)

func map_pos(point: Array) -> Vector2:
	return MAP+Vector2(point[0],point[1])*MAP_STEP

func draw_map() -> void:
	var atlas = ReutineRoomArt.art_texture("minigames/delivery_map_markers")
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
					if atlas:
						draw_tile(atlas,3,Rect2(middle-Vector2(23,23),Vector2(46,46)))
						continue
					stroke(middle-Vector2(9,9),middle+Vector2(9,9),RED,5)
					stroke(middle+Vector2(-9,9),middle+Vector2(9,-9),RED,5)
	for i in range(1,data.path.size()):
		stroke(map_pos(data.path[i-1]),map_pos(data.path[i]),GOLD,6)
	for y in range(4):
		for x in range(5):
			var point = [x,y]
			var pos = map_pos(point)
			if atlas:
				var marker = 0
				if point in Rules.stops(data): marker = 2 if point in data.path else 1
				elif point == [0,2]: marker = 4
				elif point == [2,3]: marker = 5
				var marker_size = Vector2.ONE*(28 if marker == 0 else 48)
				draw_tile(atlas,marker,Rect2(pos-marker_size/2,marker_size))
				continue
			draw_circle(pos,9,Color("6e7885"))
			if point in Rules.stops(data):
				var color = GREEN if point in data.path else GOLD
				box(Rect2(pos-Vector2(21,21),Vector2(42,42)),Color("303644"),color,2)
				stroke(pos+Vector2(-14,-4),pos+Vector2(14,-4),color,2)
				stroke(pos+Vector2(0,-17),pos+Vector2(0,17),color,2)
			elif point == [0,2]:
				draw_arc(pos,18,0,TAU,32,GREEN,3,true)
				word(pos+Vector2(-90,7),"Старт",17,Color("345d4b"))
			elif point == [2,3]:
				box(Rect2(pos-Vector2(24,22),Vector2(48,44)),Color("303644"),GOLD,2)
				word(pos+Vector2(-10,7),"☕",22,GOLD)
				word(pos+Vector2(-30,47),"Пауза",17,Color("65462f"))
	draw_arc(map_pos(data.path.back()),14,0,TAU,24,INK,2,true)
	word(Vector2(975,150),"МАРШРУТ",15,Color("65462f"))
	for i in range(Rules.ROUTE_LIMIT):
		box(Rect2(982,180+i*19,42,12),GOLD if i<data.path.size()-1 else Color("414754"),Color.TRANSPARENT,0,3)
	for i in range(3):
		draw_circle(Vector2(175,235+i*55),8,GREEN if Rules.stops(data)[i] in data.path else Color("515865"))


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
				drag_offset = Vector2.ONE*tray_cell()/2
			elif data.kind == "packing" and event.button_index == MOUSE_BUTTON_RIGHT:
				for item in range(data.placements.size()):
					var step = bag_cell() if data.placements[item] != null else Vector2.ONE*tray_cell()
					for cell in Rules.cells(item,int(data.turns[item]),int(data.get("variant",0))):
						if Rect2(item_position(item)+Vector2(cell[0],cell[1])*step,step).has_point(pointer):
							selected_item = item
							rotate_selected()
							return
			elif data.kind == "parcels":
				undo_route()
	if event is InputEventMouseMotion:
		if data.kind == "network":
			hover_cell = network_cell(pointer)
		if scrubbing: scrub()
		if tracing:
			trace_at(pointer)
	queue_redraw()

func press() -> void:
	match data.kind:
		"washing": scrubbing = true
		"packing":
			if dragging>=0 and Rect2(1060,248,65,65).has_point(pointer):
				drag_turns = posmod(drag_turns+1,4)
				drag_offset = Vector2.ONE*tray_cell()/2
				return
			for item in range(data.placements.size()-1,-1,-1):
				var origin = item_position(item)
				for cell in Rules.cells(item,int(data.turns[item]),int(data.get("variant",0))):
					var step = bag_cell() if data.placements[item] != null else Vector2.ONE*tray_cell()
					if Rect2(origin+Vector2(cell[0],cell[1])*step,step).has_point(pointer):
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
		"verification":
			for column in range(2):
				for row in range(Rules.verification_case(data)[column].size()):
					if not verification_row(column,row).has_point(pointer): continue
					if Rules.verify_row(data,column == 0,row):
						feedback = 0
						update_state()
					else:
						feedback = 1.5
					return
		"coffee":
			if data.get("appliance") == "microwave":
				if MICROWAVE_SWITCH.has_point(pointer):
					if pouring:
						pouring = false
						if float(data.fill) >= 0.54: data.stage = 2
					else:
						data.fill = 0.0
						data.overflow = false
						pouring = true
					update_state()
			elif data.overflow and Rect2(520,305,125,145).has_point(pointer):
				data.stage = 0
				data.fill = 0.0
				data.espresso = 0.0
				data.overflow = false
				update_state()
			elif not data.overflow and (COFFEE_SWITCH if int(data.stage)==0 else MILK_PITCHER).has_point(pointer):
				pouring = true
		"parcels":
			if pointer.distance_to(map_pos(data.path.back()))<28:
				tracing = true

func release() -> void:
	scrubbing = false
	if dragging>=0:
		var at = pointer-drag_offset
		var cell = Vector2i(((at-BAG)/bag_cell()+Vector2(0.5,0.5)).floor())
		if not Rules.place(data,dragging,cell,drag_turns):
			feedback = 0.5
		else:
			update_state()
		dragging = -1
	if pouring and data.get("appliance") != "microwave":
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
	var size = Rules.network_size(data)
	if not Rect2(NETWORK,Vector2.ONE*368).has_point(at): return -1
	var cell = Vector2i((at-NETWORK)/(368.0/size))
	return cell.y*size+cell.x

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
	scrubbing = false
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
		if data.get("appliance") == "microwave":
			data.fill = minf(0.68,float(data.fill)+delta/10.0)
			if data.fill >= 0.68: data.overflow = true
		else: Rules.pour(data,delta*(0.15+0.02*int(data.get("variant",0))+0.025*sin(elapsed*2)))
		if data.overflow:
			pouring = false
			changed.emit()
		queue_redraw()
