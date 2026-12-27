class_name ReutineRoomArt
extends Control

var location: String = "bedroom"
var person: String = "alex"
var night: bool = false
var ink: bool = false
var visitor: String = "mia"
var fourth_revealed: bool = false
var font: Font = ThemeDB.fallback_font
const DARK = Color("191d29")
const LINE = Color("282633")
const WOOD = Color("674b4a")
const GOLD = Color("e8bb82")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func box(r: Rect2, color: Color, radius: float = 0.0) -> void:
	if radius == 0:
		draw_rect(r, color)
	else:
		var style = StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(int(radius))
		draw_style_box(style, r)

func line(a: Vector2, b: Vector2, c: Color = LINE, width: float = 3.0) -> void:
	draw_line(a, b, c, width, true)

func word(at: Vector2, value: String, size: int = 18, color: Color = GOLD) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func cup(x: float, y: float, small: bool = false) -> void:
	var w = 40.0 if small else 63.0
	poly([Vector2(x-w/2,y), Vector2(x+w/2,y), Vector2(x+w/2-7,y+72), Vector2(x-w/2+7,y+72)], Color("dfcfb0"))
	box(Rect2(x-w/2-3,y-5,w+6,10), Color("a28673"), 4)
	if ink:
		draw_arc(Vector2(x,y+30),15,0,TAU,24,WOOD,2,true)
		line(Vector2(x-8,y+28),Vector2(x-5,y+28))
		line(Vector2(x+5,y+28),Vector2(x+8,y+28))
		draw_arc(Vector2(x,y+31),7,0,PI,16,WOOD,2,true)
	else:
		word(Vector2(x-20,y+44),"пауза",12,WOOD)
	for i in range(3):
		line(Vector2(x-15+i*15,y-15),Vector2(x-10+i*15,y-32),Color(0.9,0.8,0.7,0.25),2)

func plant(x: float, y: float) -> void:
	poly([Vector2(x-30,y),Vector2(x+30,y),Vector2(x+22,y+45),Vector2(x-22,y+45)],Color("b17e65"))
	line(Vector2(x,y),Vector2(x,y-80),Color("6c8c79"),4)
	for i in range(5):
		var dy = y-12-i*14
		var direction = -1 if i%2 == 0 else 1
		draw_ellipse_leaf(Vector2(x+direction*15,dy),direction)

func draw_ellipse_leaf(at: Vector2, direction: int) -> void:
	poly([at+Vector2(-direction*16,6),at+Vector2(direction*7,-15),at+Vector2(direction*24,-17),at+Vector2(direction*16,0)],Color("668779"))

func window(r: Rect2) -> void:
	box(Rect2(r.position-Vector2(12,12),r.size+Vector2(24,24)),Color("302f3c"),4)
	box(r, Color("354354") if night else Color("778d94"))
	for i in range(7):
		var x = r.position.x+i*r.size.x/7
		var h = 50+(i*37)%95
		box(Rect2(x,r.end.y-h,r.size.x/7-3,h),Color("394552") if night else Color("596f79"))
		for j in range(3):
			box(Rect2(x+8,r.end.y-h+12+j*23,8,10), Color("b09a77") if night else Color("97a3a0"))
	line(Vector2(r.get_center().x,r.position.y),Vector2(r.get_center().x,r.end.y),Color("343340"),8)
	line(Vector2(r.position.x,r.get_center().y),Vector2(r.end.x,r.get_center().y),Color("343340"),7)
	for i in range(14):
		var x = r.position.x+14+(i*47)%int(r.size.x-20)
		var y = r.position.y+12+(i*31)%int(r.size.y-20)
		line(Vector2(x,y),Vector2(x-4,y+12),Color(0.7,0.8,0.85,0.22),1)

func lamp(x: float, y: float) -> void:
	line(Vector2(x,60),Vector2(x,y),Color("292632"),3)
	for i in range(5,0,-1):
		draw_circle(Vector2(x,y+30),28+i*15,Color(1.0,0.72,0.4,0.012*i))
	poly([Vector2(x-37,y+25),Vector2(x-18,y),Vector2(x+18,y),Vector2(x+37,y+25)],Color("292a34"))
	box(Rect2(x-32,y+24,64,5),GOLD,3)

func character(x: float, y: float, who: String) -> void:
	var skin = Color("d2a189")
	var hair = Color("38303a")
	var shirt = Color("78928a")
	if who == "sam":
		hair = Color("8d6351")
		shirt = Color("b18a62")
	if who == "alex":
		shirt = Color("8b92a3")
	# Independent original placeholder portraits.
	box(Rect2(x-25,y+58,50,45),skin,12)
	poly([Vector2(x-70,y+106),Vector2(x-24,y+80),Vector2(x+24,y+80),Vector2(x+70,y+106),Vector2(x+84,y+235),Vector2(x-84,y+235)],shirt)
	if who == "mia":
		poly([Vector2(x-35,y+100),Vector2(x+35,y+100),Vector2(x+52,y+235),Vector2(x-52,y+235)],Color("454657"))
		line(Vector2(x-30,y+95),Vector2(x-35,y+135),GOLD,3)
		line(Vector2(x+30,y+95),Vector2(x+35,y+135),GOLD,3)
	box(Rect2(x-40,y-17,80,98),skin,32)
	poly([Vector2(x-44,y+30),Vector2(x-47,y-10),Vector2(x-25,y-36),Vector2(x+20,y-40),Vector2(x+45,y-12),Vector2(x+42,y+24),Vector2(x+22,y-1),Vector2(x-7,y+9),Vector2(x-23,y-2)],hair)
	line(Vector2(x-24,y+29),Vector2(x-12,y+30),LINE,3)
	line(Vector2(x+12,y+30),Vector2(x+24,y+29),LINE,3)
	line(Vector2(x+1,y+36),Vector2(x-2,y+47),Color("b67f70"),2)
	line(Vector2(x-8,y+59),Vector2(x+9,y+58),Color("8c615d"),2)
	if who == "sam":
		box(Rect2(x-45,y-26,92,17),Color("685957"),7)
		box(Rect2(x-55,y-16,110,7),Color("685957"),3)
	line(Vector2(x-68,y+147),Vector2(x-50,y+207),skin,20)
	line(Vector2(x+68,y+147),Vector2(x+50,y+207),skin,20)
	line(Vector2(x-50,y+207),Vector2(x+25,y+211),skin,17)

const BACKGROUNDS = {
	"alex_room":"alex_bedroom_morning", "alex_hall":"alex_entryway_morning", "alex_home":"alex_bedroom_evening",
	"alex_kitchen":"alex_kitchen_morning", "mia_room":"mia_room_morning", "sam_room":"sam_room_morning",
	"alex_street":"street_cafe_morning", "sam_deliveries":"delivery_entry_day", "sam_call":"street_cafe_evening",
	"alex_office":"alex_office_day", "alex_afternoon":"alex_office_day", "alex_lunch":"office_kitchen_lunch",
	"alex_cafe":"cafe_morning_empty", "mia_shift":"cafe_barista_morning_furnished", "mia_evening":"cafe_evening_empty", "sam_evening":"cafe_evening_empty"
}
var episode: String
var board_art: String
var window_view: bool

static var textures: Dictionary = {}

static func art_texture(path: String) -> Texture2D:
	var source = "res://assets/art/"+path+".png"
	var texture: Texture2D = textures.get(source)
	if texture == null:
		if ResourceLoader.exists(source, "Texture2D"):
			texture = ResourceLoader.load(source, "Texture2D") as Texture2D
		if texture == null and FileAccess.file_exists(source):
			var bitmap = Image.load_from_file(source)
			if bitmap != null and not bitmap.is_empty():
				texture = ImageTexture.create_from_image(bitmap)
		if texture != null:
			textures[source] = texture
	return texture

func paint_asset(path: String, rect: Rect2, tint: Color = Color.WHITE) -> bool:
	var texture = art_texture(path)
	if texture == null:
		return false
	draw_texture_rect(texture,rect,false,tint)
	return true

func paint_scene() -> bool:
	var canvas = Rect2(0,0,1280,720)
	if window_view:
		if paint_asset("locations/mia_window_crowd",canvas): return true
		if not paint_asset("locations/street_cafe_morning",canvas): return false
		paint_asset("characters/alex_neutral",Rect2(725,165,188,282))
		draw_rect(canvas,Color(0.19,0.28,0.38,0.16))
		draw_rect(Rect2(612,0,13,720),Color("3a2932"))
		return true
	if not board_art.is_empty():
		return paint_asset("minigames/"+board_art,canvas)
	if location in ["menu","dream","astral"]:
		if not paint_asset("locations/astral_background",canvas): return false
		if location == "astral":
			for i in range(7):
				var available = i<3 or (i==3 and fourth_revealed)
				paint_asset("characters/unknown_silhouette",Rect2(40+i*172,192,160,240), Color(1.65,1.65,1.65) if available else Color(0.7,0.7,0.8,0.55))
		return true
	if not BACKGROUNDS.has(episode): return false
	if not paint_asset("locations/"+BACKGROUNDS[episode],canvas): return false
	if episode == "sam_deliveries":
		var resident = art_texture("characters/delivery_resident")
		if resident:
			var dimensions = resident.get_size() * (354.0/resident.get_height())
			draw_texture_rect(resident,Rect2(Vector2(587-dimensions.x/2,582-dimensions.y),dimensions),false)
	if episode in ["alex_street","sam_deliveries"]:
		paint_asset("items/missing_notice",Rect2(595,220,110,145) if episode == "alex_street" else Rect2(915,225,120,160))
	if location == "cafe" and (episode != "mia_shift" or visitor != "alex" or coffee_visit):
		var portrait = visitor+"_neutral"
		if ink and visitor == "alex": portrait = "alex_surprised"
		if ink and visitor == "mia": portrait = "mia_smile"
		var placement = Rect2(357,125,228,342)
		if episode == "mia_shift": placement = Rect2(438,132,340,510)
		if visitor == "sam": placement = Rect2(438,112,315,472.5)
		if visitor == "mia": placement = Rect2(350,112,318,477)
		paint_asset("characters/"+portrait,placement)
		if visitor in ["mia","sam"] or episode == "mia_shift":
			var backdrop = art_texture("locations/"+BACKGROUNDS[episode])
			if backdrop:
				var counter_top = 563.0 if episode == "mia_shift" else 500.0
				var counter = Rect2(placement.position.x,counter_top,placement.size.x,720-counter_top)
				var scale_to_texture = backdrop.get_size()/canvas.size
				draw_texture_rect_region(backdrop,counter,Rect2(counter.position*scale_to_texture,counter.size*scale_to_texture))
	if episode == "alex_cafe":
		paint_asset("items/coffee_cup_"+("drawing" if ink else "plain"),Rect2(588,435,123,123))
	if episode in ["alex_office","alex_afternoon"]:
		paint_asset("characters/colleague_neutral",Rect2(722,106,354,531))
		var office_texture = art_texture("locations/alex_office_day")
		if office_texture:
			var tabletop = Rect2(740,536,386,184)
			var scale_to_texture = office_texture.get_size()/canvas.size
			draw_texture_rect_region(office_texture,tabletop,Rect2(tabletop.position*scale_to_texture,tabletop.size*scale_to_texture))
	return true

var coffee_visit: bool

func _draw() -> void:
	if paint_scene(): return
	box(Rect2(0,0,1280,720),DARK)
	if location in ["astral", "menu", "dream"]:
		astral()
		return
	if location == "street":
		street()
	elif location == "cafe":
		cafe()
	elif location in ["kitchen","office_kitchen"]:
		box(Rect2(0,0,1280,555),Color("5b5b65"))
		window(Rect2(100,110,290,170))
		box(Rect2(120,390,880,135),Color("735c52"))
		box(Rect2(105,375,910,22),Color("b09a81"))
		box(Rect2(310,352,180,18),Color("ded0b7"),8)
		box(Rect2(335,322,110,29),Color("bb956b"),5)
		box(Rect2(785,280,110,95),Color("b2b4ad"),12)
		line(Vector2(815,280),Vector2(855,280),Color("363d48"),7)
		box(Rect2(580,250,95,115),Color("d4c7ac"))
		if location == "office_kitchen":
			box(Rect2(390,260,300,115),Color("92979b"),7)
			box(Rect2(405,273,218,87),Color("28323d"),5)
			draw_circle(Vector2(650,318),15,Color("d8c6a9"))
		box(Rect2(1080,145,130,370),Color("6c5959"),4)
	elif location == "office":
		office()
	else:
		bedroom()
	# Foreground and soft atmospheric bands.
	for i in range(16):
		box(Rect2(0,520+i*4,1280,4),Color(0.07,0.08,0.12,i/20.0))

func bedroom() -> void:
	box(Rect2(0,60,1280,450),Color("55515b") if not night else Color("353847"))
	box(Rect2(0,410,1280,150),Color("34323d"))
	for i in range(8):
		line(Vector2(i*190,410),Vector2(i*190-180,560),Color("413b44"),2)
	window(Rect2(100,110,290,170))
	box(Rect2(1030,145,165,366),Color("37313b"),5)
	box(Rect2(1045,163,135,334),Color("6c5959"),3)
	draw_circle(Vector2(1160,337),5,GOLD)
	box(Rect2(75,363,200,30),WOOD,4)
	box(Rect2(90,390,165,105),Color("493d45"),3)
	box(Rect2(145,318,105,47),Color("242934"),5)
	word(Vector2(158,339),"07:10" if person == "alex" else "06:50" if person == "mia" else "07:25",18,Color("d2baa0"))
	word(Vector2(158,356),"17 / 10",12,Color("b09b85"))
	poly([Vector2(280,421),Vector2(440,370),Vector2(635,422),Vector2(495,540),Vector2(280,520)],Color("554953"))
	poly([Vector2(295,416),Vector2(435,380),Vector2(602,424),Vector2(480,514),Vector2(295,501)],Color("a098a0"))
	box(Rect2(326,399,113,36),Color("d6c6b5"),13)
	poly([Vector2(435,415),Vector2(600,425),Vector2(480,514),Vector2(341,506)],Color("737985"))
	box(Rect2(580,352,345,25),WOOD,3)
	box(Rect2(605,377,14,145),Color("463944"))
	box(Rect2(884,377,14,145),Color("463944"))
	for i in range(3):
		box(Rect2(625+i*16,308+i*5,115,43),Color("c8bba4"))
		line(Vector2(637+i*16,320+i*5),Vector2(707+i*16,323+i*5),Color("927c70"),2)
	box(Rect2(820,250,10,102),Color("a58c78"),3)
	poly([Vector2(778,277),Vector2(800,222),Vector2(848,222),Vector2(869,277)],Color("c49b77"))
	draw_circle(Vector2(823,290),65,Color(1,0.74,0.48,0.07))
	plant(960,365)
	box(Rect2(457,435,74,60),Color("9b775e"),10)
	draw_arc(Vector2(494,438),21,PI,TAU,16,Color("a78970"),5,true)
	if location == "studio":
		for i in range(4):
			box(Rect2(475+i*90,125+(i%2)*18,65,91),Color("d6c8ad"))
			draw_arc(Vector2(508+i*90,162+(i%2)*18),18,0,TAU,20,Color("8f7770"),2,true)

func cafe() -> void:
	box(Rect2(0,65,1280,465),Color("4a383f"))
	for row in range(11):
		for col in range(15):
			var x = col*95-(45 if row%2 else 0)
			box(Rect2(x,75+row*37,91,33),Color("563e45") if (row+col)%3 else Color("5d454a"),3)
	window(Rect2(48,142,273,250))
	word(Vector2(86,195),"п а у з а",28,Color("d7af8b"))
	box(Rect2(725,185,305,13),Color("ac8971"))
	box(Rect2(730,305,300,13),Color("ac8971"))
	for i in range(5):
		box(Rect2(750+i*52,142,34,42),Color("9a7e65") if i%2 else Color("6b8079"),4)
	plant(774,268)
	box(Rect2(850,225,164,143),Color("393d46"),7)
	box(Rect2(861,235,140,40),Color("72777a"),4)
	word(Vector2(880,263),"ESPRESSO",13,Color("d5c6b1"))
	line(Vector2(899,284),Vector2(899,313),GOLD,5)
	line(Vector2(970,284),Vector2(970,313),GOLD,5)
	box(Rect2(1085,140,137,360),Color("2b303c"),6)
	box(Rect2(1096,157,113,225),Color("59616c"),4)
	line(Vector2(1100,260),Vector2(1200,260),Color("30323d"),8)
	lamp(160,115)
	lamp(580,125)
	character(462,244,visitor)
	box(Rect2(0,455,1280,100),Color("3a3038"))
	box(Rect2(0,442,1280,23),Color("a07861"),5)
	box(Rect2(0,465,1280,7),Color("5e4243"))
	cup(653,401)
	box(Rect2(865,418,125,24),Color("b99a81"),3)
	line(Vector2(922,420),Vector2(970,408),Color("ddbd85"),3)
	word(Vector2(57,514),"П А У З А  /  кофе и немного времени",15,Color("b49b87"))

func street() -> void:
	box(Rect2(0,65,1280,490),Color("65717e") if not night else Color("303c52"))
	box(Rect2(0,119,580,360),Color("604d53"))
	box(Rect2(605,90,675,390),Color("545362"))
	for col in range(6):
		box(Rect2(640+col*106,128,64,114),Color("343b4b"),3)
		box(Rect2(647+col*106,136,50,92),Color("8f9698") if not night else Color("b49c7a"))
	box(Rect2(140,173,375,309),Color("34343f"),5)
	box(Rect2(159,216,190,228),Color("6f7a7c"))
	box(Rect2(364,216,132,265),Color("7a7778"))
	box(Rect2(150,160,358,51),Color("9f806a"),3)
	word(Vector2(226,195),"П А У З А",28,Color("f1dbb8"))
	for i in range(7):
		poly([Vector2(140+i*54,209),Vector2(194+i*54,209),Vector2(204+i*54,237),Vector2(130+i*54,237)],Color("b29b83") if i%2 else Color("775b59"))
	box(Rect2(980,264,165,219),Color("333846"))
	box(Rect2(1000,282,123,201),Color("66616a"))
	box(Rect2(715,325,76,94),Color("c7c0ab"))
	word(Vector2(722,344),"ПРОПАЛ",12,Color("5f5557"))
	box(Rect2(736,354,32,31),Color("89838a"))
	for i in range(3):
		line(Vector2(724,395+i*6),Vector2(780,395+i*6),Color("8b8177"),1)
	poly([Vector2(0,476),Vector2(1280,476),Vector2(1280,560),Vector2(0,560)],Color("444956"))
	for i in range(6):
		line(Vector2(i*250,483),Vector2(i*250-120,560),Color("68646b"),2)
	for i in range(20):
		var x = 25+i*65
		line(Vector2(x,92+(i*47)%330),Vector2(x-10,125+(i*47)%330),Color(0.8,0.85,0.9,0.15),1)

func office() -> void:
	box(Rect2(0,65,1280,490),Color("696570"))
	window(Rect2(730,120,308,216))
	box(Rect2(70,170,210,180),Color("8d7e7b"),3)
	for i in range(5):
		box(Rect2(90+i*33,195+(i%2)*20,25,100),Color("c6b8a5") if i%2 else Color("798584"),2)
	character(958,245,"alex")
	box(Rect2(295,425,830,26),Color("b09b87"),3)
	box(Rect2(335,450,28,95),Color("45444f"))
	box(Rect2(1040,450,28,95),Color("45444f"))
	box(Rect2(418,245,248,161),Color("303541"),7)
	box(Rect2(431,258,222,129),Color("a4b2b1"),3)
	for i in range(6):
		box(Rect2(449,278+i*15,145-i%3*25,4),Color("788f92"),2)
	box(Rect2(528,405,22,25),Color("393b47"))
	box(Rect2(485,424,110,6),Color("393b47"))
	box(Rect2(435,452,250,21),Color("85838a"),3)
	plant(172,383)
	box(Rect2(1100,160,130,350),Color("4d4652"),4)
	draw_circle(Vector2(1120,340),5,GOLD)

func astral() -> void:
	for i in range(15):
		draw_circle(Vector2(640,350),420-i*25,Color(0.19+i*0.003,0.22+i*0.003,0.29+i*0.004,0.12))
	for i in range(90):
		var x = 20+(i*137)%1240
		var y = 80+(i*79)%590
		draw_circle(Vector2(x,y),1.0 if i%3 else 1.8,Color(0.8,0.77,0.7,0.12+(i%5)*0.07))
	if location == "astral":
		for i in range(7):
			var x = 120+i*172
			var y = 320+sin(i*0.8)*25
			var c = Color("9ba9b0") if i<3 or (i == 3 and fourth_revealed) else Color("404754")
			if i == 3 and fourth_revealed:
				for ring in range(4):
					draw_circle(Vector2(x,y+5),70+ring*17,Color(0.65,0.72,0.78,0.035))
			draw_circle(Vector2(x,y-44),18,c)
			poly([Vector2(x-15,y-23),Vector2(x+15,y-23),Vector2(x+31,y+72),Vector2(x-31,y+72)],c)
			draw_arc(Vector2(x,y+79),42,0,TAU,48,Color("647581") if i<3 else Color("303948"),1,true)
			if i<2:
				line(Vector2(x+35,y),Vector2(x+137,y+sin((i+1)*0.8)*25),Color(0.65,0.64,0.6,0.18),1)
