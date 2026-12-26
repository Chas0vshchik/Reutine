extends RefCounted

const Rules = preload("res://scripts/puzzle_rules.gd")
const ROUTE = [[0,2],[0,1],[0,0],[1,0],[2,0],[3,0],[3,1],[4,1],[4,2],[4,3],[3,3],[2,3]]

static func pack_bag(data: Dictionary, item: int = 0) -> bool:
	if item == 3:
		return true
	for turn in range(4):
		for y in range(3):
			for x in range(5):
				if Rules.place(data,item,Vector2i(x,y),turn):
					if pack_bag(data,item+1):
						return true
					data.placements[item] = null
	return false

static func solve(data: Dictionary) -> bool:
	match data.kind:
		"packing":
			if not pack_bag(data):
				return false
		"network":
			var solution = Rules.solved_network(int(data.get("variant",0)))
			for i in range(16):
				var steps = 0
				while int(data.board[i]) != int(solution[i]) and steps<4:
					data.board[i] = Rules.rotate_mask(int(data.board[i]))
					steps += 1
		"coffee":
			Rules.pour(data,0.28)
			Rules.release_pour(data)
			Rules.pour(data,0.58)
			Rules.release_pour(data)
		"parcels":
			for point in ROUTE.slice(1):
				if not Rules.route_to(data,point):
					return false
	return Rules.complete(data)
