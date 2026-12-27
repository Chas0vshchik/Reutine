class_name ReutinePuzzleRules
extends RefCounted

const SHAPES = [ [[0,0],[0,1],[0,2],[1,2]], [[0,0],[1,0],[0,1],[1,1]], [[0,0],[1,0],[2,0]], [[0,0],[1,0],[1,1],[1,2],[0,2]], [[0,0],[1,0],[1,1],[2,1]] ]
const BLOCKED = [[0,0],[4,2]]
const DIRECTIONS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const STOPS = [[1,0],[3,1],[4,3]]
const ROADBLOCKS = [[[1,1],[2,1]], [[2,1],[3,1]], [[2,2],[2,3]], [[3,2],[3,3]]]
const ROUTE_LIMIT = 13

static func create(kind: String, variant: int = 0, expanded: bool = false) -> Dictionary:
	var data = {"kind":kind,"layout":2,"remaining":35.0,"variant":variant}
	match kind:
		"packing":
			data.merge({"placements":[null,null,null],"turns":[0,0,0]})
			if expanded:
				data.placements.append_array([null,null])
				data.turns.append_array([0,0])
		"network":
			var board = solved_network(variant, 5 if expanded else 4)
			for i in range(board.size()):
				for turn in range(1+posmod(i*7+variant,3)):
					board[i] = rotate_mask(board[i])
			data["board"] = board
		"verification": data.merge({"missing_found":false,"duplicate_found":false})
		"washing": data["clean"] = []
		"coffee": data.merge({"stage":0,"fill":0.0,"espresso":0.0,"overflow":false})
		"parcels": data["path"] = [[0,2]]
	return data

static func cells(item: int, turns: int, variant: int = 0) -> Array:
	var result: Array = SHAPES[item].duplicate(true)
	if item == 0 and variant%3 == 1: result = [[0,0],[1,0],[2,0],[1,1]]
	if item == 0 and variant%3 == 2: result = [[1,0],[2,0],[0,1],[1,1]]
	for turn in range(posmod(turns,4)):
		for i in range(result.size()):
			result[i] = [-result[i][1],result[i][0]]
		var min_x: int = 0
		var min_y: int = 0
		for point in result:
			min_x = mini(min_x,point[0])
			min_y = mini(min_y,point[1])
		for point in result:
			point[0] -= min_x
			point[1] -= min_y
	return result

static func bag_size(data: Dictionary) -> Vector2i:
	return Vector2i(6,4) if data.placements.size() == 5 else Vector2i(5,3)

static func bag_blocked(data: Dictionary) -> Array:
	return [[0,0],[5,3],[2,1]] if data.placements.size() == 5 else BLOCKED

static func can_place(data: Dictionary, item: int, at: Vector2i, turns: int) -> bool:
	var occupied = bag_blocked(data).duplicate(true)
	var dimensions = bag_size(data)
	for other in range(data.placements.size()):
		if other == item or data.placements[other] == null:
			continue
		for cell in cells(other,int(data.turns[other]),int(data.get("variant",0))):
			occupied.append([cell[0]+data.placements[other][0],cell[1]+data.placements[other][1]])
	for cell in cells(item,turns,int(data.get("variant",0))):
		var point = [at.x+cell[0],at.y+cell[1]]
		if point[0]<0 or point[0]>=dimensions.x or point[1]<0 or point[1]>=dimensions.y or point in occupied:
			return false
	return true

static func place(data: Dictionary, item: int, at: Vector2i, turns: int) -> bool:
	if not can_place(data,item,at,turns):
		return false
	data.placements[item] = [at.x,at.y]
	data.turns[item] = posmod(turns,4)
	return true

static func rotate_mask(mask: int) -> int:
	return ((mask << 1) & 15) | ((mask >> 3) & 1)

static func solved_network(variant: int = 0, size: int = 4) -> Array:
	var routes = [
		[[0,0],[1,0],[1,1],[2,1],[2,2],[1,2],[0,2],[0,3]],
		[[0,0],[0,1],[1,1],[1,2],[2,2],[2,1],[2,0],[3,0]],
		[[0,0],[1,0],[2,0],[2,1],[1,1],[0,1],[0,2],[0,3]]]
	if size == 5:
		routes = [[[0,0],[1,0],[2,0],[2,1],[1,1],[1,2],[2,2],[3,2],[3,3],[2,3],[1,3],[0,3],[0,4]], [[0,0],[0,1],[0,2],[1,2],[1,1],[2,1],[2,2],[2,3],[3,3],[4,3],[4,2],[4,1],[4,0]], [[0,0],[1,0],[1,1],[2,1],[3,1],[3,2],[4,2],[4,3],[3,3],[3,4],[2,4],[1,4],[0,4]]]
	var path: Array[Vector2i] = []
	for point in routes[posmod(variant,3)]: path.append(Vector2i(point[0],point[1]))
	var result: Array = []
	result.resize(size*size)
	result.fill(5)
	for i in range(path.size()):
		var prev = path[i-1] if i>0 else Vector2i(-1,0)
		var after = path[i+1] if i<path.size()-1 else (Vector2i(size,0) if variant%2 else Vector2i(0,size))
		var mask: int = 0
		for direction in range(4):
			if path[i]+DIRECTIONS[direction] in [prev,after]:
				mask |= 1 << direction
		result[path[i].y*size+path[i].x] = mask
	if size == 5:
		for index in [6,12,18]: result[index] = 15
	return result

static func network_size(data: Dictionary) -> int:
	return 5 if data.board.size() == 25 else 4

static func network_exit(data: Dictionary) -> int:
	var size = network_size(data)
	return size-1 if int(data.get("variant",0))%2 else size*(size-1)

static func recipe(data: Dictionary) -> Vector2:
	return [Vector2(0.28,0.86),Vector2(0.36,0.80),Vector2(0.22,0.92)][posmod(int(data.get("variant",0)),3)]

static func stops(data: Dictionary) -> Array:
	return [STOPS, [[0,0],[3,0],[4,3]], [[1,0],[4,1],[3,3]]][posmod(int(data.get("variant",0)),3)]

static func dirt_count(data: Dictionary) -> int:
	return 6+posmod(int(data.get("variant",0)),3)

static func powered(data: Dictionary) -> Array:
	var reached: Array = []
	if (int(data.board[0]) & 8) == 0:
		return reached
	var pending: Array = [0]
	while not pending.is_empty():
		var index: int = pending.pop_front()
		if index in reached:
			continue
		reached.append(index)
		var size = network_size(data)
		var point = Vector2i(index%size,index/size)
		for direction in range(4):
			var other = point+DIRECTIONS[direction]
			if other.x<0 or other.x>=size or other.y<0 or other.y>=size:
				continue
			var next_index = other.y*size+other.x
			if (int(data.board[index]) & (1<<direction)) and (int(data.board[next_index]) & (1<<((direction+2)%4))):
				pending.append(next_index)
	return reached

static func road_open(a: Array, b: Array, variant: int = 0) -> bool:
	if absi(a[0]-b[0])+absi(a[1]-b[1]) != 1 or b[0]<0 or b[0]>4 or b[1]<0 or b[1]>3:
		return false
	for index in range(ROADBLOCKS.size()):
		if variant>0 and index == variant-1: continue
		var edge = ROADBLOCKS[index]
		if (a == edge[0] and b == edge[1]) or (b == edge[0] and a == edge[1]):
			return false
	return true

static func route_to(data: Dictionary, point: Array) -> bool:
	var path: Array = data.path
	if path.size()>1 and point == path[path.size()-2]:
		path.pop_back()
		return true
	if path.size()>ROUTE_LIMIT or point in path or not road_open(path.back(),point,int(data.get("variant",0))):
		return false
	path.append(point)
	return true

static func pour(data: Dictionary, delta: float) -> void:
	if data.overflow:
		return
	data.fill = minf(1.05,float(data.fill)+delta)
	var target: float = recipe(data).x if int(data.stage) == 0 else recipe(data).y
	if data.fill > target+0.065:
		data.overflow = true

static func release_pour(data: Dictionary) -> bool:
	if data.overflow:
		return false
	var target: float = recipe(data).x if int(data.stage) == 0 else recipe(data).y
	if absf(float(data.fill)-target) <= 0.045:
		if int(data.stage) == 0:
			data.espresso = data.fill
		data.stage = int(data.stage)+1
		return true
	return false

const VERIFICATION_CASES = [
	[[104,140,144,401,414,440], [414,104,144,440,140,414], 401,414],
	[[210,212,221,231,312,321], [312,221,210,321,212,221], 231,221],
	[[305,350,355,503,530,553], [503,355,553,305,503,530], 350,503]
]

static func verification_case(data: Dictionary) -> Array:
	return VERIFICATION_CASES[posmod(int(data.get("variant",0)),VERIFICATION_CASES.size())]

static func verify_row(data: Dictionary, expected: bool, row: int) -> bool:
	var scenario = verification_case(data)
	var column = 0 if expected else 1
	if row < 0 or row >= scenario[column].size() or scenario[column][row] != scenario[column+2]:
		return false
	data["missing_found" if expected else "duplicate_found"] = true
	return true

static func complete(data: Dictionary) -> bool:
	match data.kind:
		"packing": return not null in data.placements
		"network":
			var goal = network_exit(data)
			return goal in powered(data) and (int(data.board[goal]) & (2 if int(data.get("variant",0))%2 else 4)) != 0
		"washing": return data.clean.size() == dirt_count(data)
		"verification": return data.get("missing_found",false) and data.get("duplicate_found",false)
		"coffee": return int(data.stage) == 2 and not data.overflow
		"parcels":
			if data.path.back() != [2,3]:
				return false
			for stop in stops(data):
				if not stop in data.path:
					return false
			return data.path.size()-1 <= ROUTE_LIMIT
	return false

static func valid(data: Dictionary) -> bool:
	if data.get("layout") != 2 or not data.get("kind") in ["packing","network","coffee","parcels","verification","washing"]:
		return false
	if not (data.get("remaining") is float or data.get("remaining") is int) or data.remaining<0 or data.remaining>35:
		return false
	match data.kind:
		"packing":
			if not data.get("placements") is Array or not data.get("turns") is Array or data.placements.size() not in [3,5] or data.turns.size()!=data.placements.size():
				return false
			for i in range(data.placements.size()):
				if not whole(data.turns[i],0,3):
					return false
				var point = data.placements[i]
				if point != null:
					if not grid_point(point,bag_size(data).x,bag_size(data).y):
						return false
			for i in range(data.placements.size()):
				if data.placements[i] != null and not can_place(data,i,Vector2i(data.placements[i][0],data.placements[i][1]),int(data.turns[i])):
					return false
		"network":
			if not data.get("board") is Array or data.board.size() not in [16,25]:
				return false
			var solved = solved_network(int(data.get("variant",0)),network_size(data))
			for i in range(data.board.size()):
				if not whole(data.board[i],1,15):
					return false
				var possible = int(solved[i])
				var found = false
				for turn in range(4):
					found = found or possible == int(data.board[i])
					possible = rotate_mask(possible)
				if not found:
					return false
		"washing":
			if not data.get("clean") is Array: return false
			for spot in data.clean:
				if not whole(spot,0,dirt_count(data)-1) or data.clean.count(spot)!=1: return false
		"verification":
			if data.has("missing_found"):
				return data.missing_found is bool and data.get("duplicate_found") is bool
			return data.get("order") is Array or whole(data.get("passed"),0,3)
		"coffee":
			if not whole(data.get("stage"),0,2) or not data.get("overflow") is bool:
				return false
			for key in ["fill","espresso"]:
				if not (data.get(key) is float or data.get(key) is int) or data[key]<0 or data[key]>1.05:
					return false
		"parcels":
			if not data.get("path") is Array or data.path.is_empty() or data.path.size()>ROUTE_LIMIT+1:
				return false
			for point in data.path:
				if not grid_point(point,5,4) or data.path.count(point)!=1:
					return false
			if data.path[0] != [0,2]:
				return false
			for i in range(1,data.path.size()):
				if not road_open(data.path[i-1],data.path[i],int(data.get("variant",0))):
					return false
	return true

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value == floor(value) and value >= low and value <= high

static func grid_point(point: Variant, width: int, height: int) -> bool:
	return point is Array and point.size()==2 and whole(point[0],0,width-1) and whole(point[1],0,height-1)
