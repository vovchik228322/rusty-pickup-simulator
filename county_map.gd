extends Control

const World:=preload("res://world.gd")
const MAP_SIZE:=Vector2(724,390)
const OVERVIEW:=0.238
const Hills:=World.Hills
const PAPER:=Color("#fff1d2")
const GOLD:=Color("#ffbc62")
const INK:=Color("#102123")
const BIKE:=Color("#69e4cd")
const TRUCK:=Color("#ffa57c")
var game
var center:=Vector2.ZERO
var zoom:=OVERVIEW
var origin:=Vector2.INF
var drag_center:=Vector2.ZERO
var dragged:=false
var cursor:=Vector2.INF
var terrain:=ShaderMaterial.new()
var spots:=[ [World.GARAGE,"Гараж"],[World.DEPOT,"Склад"],[World.SHOP,"Автомагазин"],
	[World.GAS,"АЗС «Север»"],[World.Sites.POST,"Почта"],[World.Sites.WATER,"Насосная"] ]
var hotzones:Array[Rect2]=[]
var destination:Label
var detail:Label
var clear_button:Button
var work_button:Button
var usual:Array=[]
var jobs_mode:=false

func build(owner_game) -> void:
	game=owner_game
	var row:=game.hud.action_row() as HBoxContainer
	row.add_child(self)
	custom_minimum_size=MAP_SIZE
	clip_contents=true
	mouse_default_cursor_shape=Control.CURSOR_CROSS
	mouse_exited.connect(func(): cursor=Vector2.INF; queue_redraw())
	var relief:=ColorRect.new()
	add_child(relief)
	relief.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	relief.mouse_filter=Control.MOUSE_FILTER_IGNORE
	relief.show_behind_parent=true
	terrain.shader=preload("res://assets/relief.gdshader")
	terrain.set_shader_parameter("elevations",preload("res://assets/materials/relief.png"))
	relief.material=terrain
	for i in World.STOPS.size():
		spots.append([World.STOPS[i],World.STOP_NAMES[i]])
	spots.append([Hills.WEST_SERVICE,"Сервис «Запад»"])
	spots.append([Hills.EAST_GAS,"АЗС «Восток»"])
	var side:=VBoxContainer.new()
	row.add_child(side)
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation",7)
	side.add_child(game.hud.label("НАВИГАЦИЯ",14,GOLD))
	destination=game.hud.label("",21)
	side.add_child(destination)
	detail=game.hud.label("",15,Color("#b9d1c7"))
	side.add_child(detail)
	var controls:=HBoxContainer.new()
	side.add_child(controls)
	action(controls,"Где я",PAPER,func(): focus_point(player()))
	action(controls,"Всё кольцо",PAPER,show_ring)
	usual=spots.duplicate()
	var vehicles:=HBoxContainer.new()
	side.add_child(vehicles)
	action(vehicles,"Пикап",TRUCK,func(): mark(game.truck.position,"Пикап",true))
	action(vehicles,"Мопед",BIKE,func(): mark(game.moped.position,"Мопед",true))
	work_button=action(side,"Подработки",BIKE,toggle_work)
	if game.cup.active:
		action(side,"Ворота кубка",GOLD,func(): focus_point(game.cup.gate(game.cup.sector)))
	elif game.job>=0:
		action(side,"Цель заказа",GOLD,func(): mark(game.destination(),"Цель заказа",true))
	elif game.relay.stage in [1,2,3,4]:
		action(side,"Радиомаяк",GOLD,func(): mark(game.relay.point(),"Радиомаяк",true))
	elif not game.story.ending:
		action(side,"Голос переправы",Color("#9fdfff"),func(): mark(game.story.point(),"Голос переправы",true))
	clear_button=action(side,"Убрать метку",PAPER,func(): mark(Vector3.INF,""))
	side.add_child(game.hud.label("ЛКМ   Метка или перетаскивание\nПКМ   Снять метку\nКолесо   Масштаб     M   Закрыть",15))
	if not Rect2(Vector2(15,15),MAP_SIZE-Vector2(30,30)).has_point(project(player())):
		center=flat(player())
	refresh()

func toggle_work() -> void:
	jobs_mode=not jobs_mode
	work_button.text="Все объекты" if jobs_mode else "Подработки"
	spots=usual.duplicate()
	hotzones.clear()
	if jobs_mode:
		spots.clear()
		var work=game.work
		for site in ["bank","still","vendor","salvage"]:
			spots.append([work.SITES[site],work.TITLES[site]])
		for i in work.SCRAP.size():
			if work.models.piles[i].visible:
				spots.append([work.models.piles[i].position,"Лом • %d кг"%work.SCRAP[i][1]])
	refresh()

func action(side:Container, caption:String, tint:Color, callback:Callable) -> Button:
	var btn:=Button.new()
	btn.text=caption
	btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size.y=36
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size",17)
	btn.add_theme_color_override("font_color",tint)
	for state in ["normal","hover","pressed","disabled"]:
		var style:=StyleBoxFlat.new()
		style.content_margin_left=12
		style.bg_color={"normal":Color("#30423e"),"hover":Color("#53645a"),"pressed":Color("#724e32"),"disabled":Color("#242d2b")}[state]
		style.border_width_left=3
		style.border_color=tint if state!="disabled" else Color("#37403b")
		btn.add_theme_stylebox_override(state,style)
	btn.pressed.connect(callback)
	side.add_child(btn)
	return btn

func player() -> Vector3:
	return game.truck.position if game.driving else (game.moped.position if game.riding else game.hunter.position)

func flat(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func project(p:Vector3) -> Vector2:
	return (flat(p)-center)*zoom+MAP_SIZE*0.5

func unproject(point:Vector2) -> Vector2:
	return (point-MAP_SIZE*0.5)/zoom+center

func show_ring() -> void:
	zoom=OVERVIEW
	center=Vector2.ZERO
	refresh()

func focus_point(at:Vector3) -> void:
	zoom=1.15
	center=flat(at)
	refresh()

func mark(at:Vector3, caption:String, focus:=false) -> void:
	game.waypoint=at
	game.waypoint_name=caption
	if focus:
		zoom=maxf(zoom,0.72)
		center=flat(at)
	game.save_game()
	refresh()

func refresh() -> void:
	center=center.limit_length(Hills.COUNTY_RADIUS)
	terrain.set_shader_parameter("center",center)
	terrain.set_shader_parameter("extent",MAP_SIZE/zoom)
	clear_button.disabled=not game.waypoint.is_finite()
	destination.text="Выберите место" if clear_button.disabled else game.waypoint_name
	detail.text="Расстояние по прямой" if clear_button.disabled else "%d м по прямой   /   высота %d м"%[roundi(player().distance_to(game.waypoint)),roundi(game.waypoint.y)]
	queue_redraw()

func select_at(point:Vector2) -> void:
	var nearest:=7.5
	var pin:=-1
	for i in spots.size():
		var distance:=point.distance_to(project(spots[i][0]))
		if distance<nearest:
			pin=i
			nearest=distance
	if pin>=0:
		mark(spots[pin][0],spots[pin][1])
		return
	for i in hotzones.size():
		if hotzones[i].has_point(point):
			mark(spots[i][0],spots[i][1])
			return
	var coords:=unproject(point)
	if coords.length()>Hills.COUNTY_RADIUS:
		return
	var at:=Vector3(coords.x,0,coords.y)
	at.y=World.Hills.height(at)
	mark(at,"Моя метка")

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		cursor=event.position
		if origin.is_finite() and (dragged or origin.distance_to(cursor)>4):
			dragged=true
			center=drag_center+(origin-cursor)/zoom
			refresh()
		mouse_default_cursor_shape=Control.CURSOR_DRAG if dragged else Control.CURSOR_CROSS
		queue_redraw()
	elif event is InputEventMouseButton:
		cursor=event.position
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				origin=cursor
				drag_center=center
			else:
				if not dragged and origin.distance_to(cursor)<=4 and Rect2(Vector2.ZERO,MAP_SIZE).has_point(cursor):
					select_at(cursor)
				origin=Vector2.INF
				dragged=false
				mouse_default_cursor_shape=Control.CURSOR_CROSS
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			mark(Vector3.INF,"")
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor:=unproject(cursor)
			zoom=clampf(zoom*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),0.13,7.0)
			center+=anchor-unproject(cursor)
			refresh()
		accept_event()

func text_at(p:Vector2, caption:String, tint:=PAPER, font_size:=15) -> void:
	var font:=ThemeDB.fallback_font
	draw_string_outline(font,p,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,INK)
	draw_string(font,p,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func ring(at:Vector3,color:Color,radius:float) -> void:
	draw_circle(project(at),radius,INK,false,4,true)
	draw_circle(project(at),radius,color,false,2,true)

func _draw() -> void:
	var lake:=Rect2(project(Vector3(286,0,-473.5)),Vector2(160,117)*zoom)
	draw_rect(lake,Color("#497d90"))
	for i in range(1,10):
		var stripe:=lake.position+Vector2(lake.size.x*(0.2+0.07*sin(i*3)),lake.size.y*i*0.1)
		draw_line(stripe,stripe+Vector2(lake.size.x*0.51,0),Color("#87c8de44"),1)
	draw_rect(lake,Color("#93cbd1"),false,1.5)
	if zoom>=0.63:
		text_at(lake.get_center()+Vector2(-28,4),"ОЗЕРО",Color("#caf1ff"),13)
	var origin_2d:=project(Vector3.ZERO)
	var width:=maxf(3.0,10*zoom)
	draw_circle(origin_2d,Hills.COUNTY_RADIUS*zoom,Color("#8baf9c"),false,1,true)
	for line in [[Vector3.FORWARD*Hills.RING,Vector3.BACK*Hills.RING],[Vector3(-Hills.RING,0,Hills.WEST_Z),Vector3(0,0,Hills.WEST_Z)]]:
		var start:=project(line[0])
		var end:=project(line[1])
		draw_line(start,end,INK,width+2,true)
		draw_line(start,end,Color("#e0d4b8"),width,true)
		if zoom>0.46: draw_dashed_line(start,end,Color("#5d665f"),1,6)
	draw_line(project(Vector3(0,0,Hills.ROAD_Z)),project(Vector3(Hills.EAST_X,0,Hills.ROAD_Z)),Color("#cba36c"),maxf(2,7*zoom))
	draw_arc(origin_2d,Hills.RING*zoom,0,TAU,513,INK,width+3,true)
	draw_arc(origin_2d,Hills.RING*zoom,0,TAU,513,Color("#ffd38b"),width,true)
	if zoom<0.44:
		text_at(Vector2(15,49),"КОЛЬЦО   4,52 км",GOLD,14)
	if zoom>0.62:
		text_at(project(Vector3(60,0,-347))+Vector2(0,-11),"Сосновый гребень",Color("#dfce9e"),13)
	if game.waypoint.is_finite():
		draw_dashed_line(project(player()),project(game.waypoint),GOLD,2.4,6)
	hotzones.clear()
	var labels:Array[Rect2]=[]
	for i in spots.size():
		var spot:Array=spots[i]
		var at:Vector3=spot[0]
		var pin:=project(at)
		if absf(at.x)<200 and not jobs_mode:
			draw_line(pin,project(Vector3(0,0,at.z)),Color("#c6ae88"),maxf(1.5,2.5*zoom))
		var w:=ThemeDB.fallback_font.get_string_size(spot[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var left:=at.x<0 or (jobs_mode and i in [2,3])
		var point:=pin+Vector2(-w-19 if left else 19,5)
		if jobs_mode and zoom<1.6:
			if i in [1,3]: point.y+=26 if i==1 else 8
			if i==2: point.y-=3
		elif zoom<0.55 and i<9:
			# Fan labels out from nearby sites, while keeping their pins geographically exact.
			var dy:float=[48,29,-9,12,11,-11,-2,-28,-35][i]
			point.y+=dy
			point.x+=signf(at.x)*12
		var box:=Rect2(point-Vector2(4,17),Vector2(w+8,22))
		var zone:=Rect2()
		var show_label:=not jobs_mode or i<4 or zoom>1.6 or pin.distance_to(cursor)<9 or absf(at.x)>600
		for used in labels:
			if used.intersects(box): show_label=false
		if show_label:
			labels.append(box)
			zone=box
			var leader:=point+Vector2(w+2 if left else -2,-5)
			draw_line(pin,leader,Color("#e0d4b8"),1,true)
			text_at(point,spot[1],GOLD if zone.has_point(cursor) else PAPER)
		hotzones.append(zone)
		draw_circle(pin,5,INK,true,-1,true)
		draw_circle(pin,3.5,BIKE if jobs_mode and i<4 else GOLD,true,-1,true)
	if jobs_mode:
		text_at(Vector2(15,76),"●  Работа",BIKE,14)
		text_at(Vector2(15,97),"●  Лом",GOLD,14)
		for i in 4: ring(spots[i][0],BIKE,5.5)
	if game.cup.active:
		for i in game.cup.SECTORS:
			var checkpoint:=project(game.cup.gate(i+1))
			draw_circle(checkpoint,4,BIKE if i<game.cup.splits.size() else PAPER)
		ring(game.cup.gate(game.cup.sector),GOLD,13)
	if game.job>=0: ring(game.destination(),GOLD,12)
	if not jobs_mode and game.relay.stage in [1,2,3,4]: ring(game.relay.point(),Color("#da967b"),12)
	if not jobs_mode and not game.story.ending: ring(game.story.point(),Color("#9fdfff"),10)
	ring(game.truck.position,TRUCK,8)
	ring(game.moped.position,BIKE,6)
	if game.waypoint.is_finite():
		ring(game.waypoint,GOLD,14)
		draw_circle(project(game.waypoint),4,GOLD)
	var p:=project(player())
	var heading:=Vector2.UP.rotated(-game.camera.rotation.y)
	draw_colored_polygon(PackedVector2Array([p+heading*13,p+heading.rotated(2.36)*9,p+heading.rotated(-2.36)*9]),Color.WHITE)
	text_at(Vector2(15,25),"↑  СЕВЕР",PAPER,14)
	var scale_m:=100 if zoom<1.6 else 20
	if zoom<0.44: scale_m=300
	var line:=Vector2(18,368)
	draw_line(line,line+Vector2(scale_m*zoom,0),PAPER,3)
	text_at(line+Vector2(scale_m*zoom+8,5),"%d м"%scale_m)
	if cursor.is_finite() and not dragged:
		var point:=unproject(cursor)
		if point.length()<=Hills.COUNTY_RADIUS:
			var height:=World.Hills.height(Vector3(point.x,0,point.y))
			text_at(Vector2(510,373),"X %d    Z %d    %d м"%[roundi(point.x),roundi(point.y),roundi(height)],PAPER,14)
