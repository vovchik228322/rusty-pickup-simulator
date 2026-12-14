extends Control

const World:=preload("res://world.gd")
const MAP_SIZE:=Vector2(724,390)
const HOME:=Vector2(102,-220)
const PAPER:=Color("#fff1d2")
const GOLD:=Color("#ffbc62")
const INK:=Color("#102123")
const BIKE:=Color("#69e4cd")
const TRUCK:=Color("#ffa57c")
var game
var center:=HOME
var zoom:=0.72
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
	var side:=VBoxContainer.new()
	row.add_child(side)
	side.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation",7)
	side.add_child(game.hud.label("НАВИГАЦИЯ",14,GOLD))
	destination=game.hud.label("",21)
	side.add_child(destination)
	detail=game.hud.label("",15,Color("#b9d1c7"))
	side.add_child(detail)
	action(side,"Показать меня",PAPER,func(): focus_point(player()))
	action(side,"Пикап",TRUCK,func(): mark(game.truck.position,"Пикап",true))
	action(side,"Мопед",BIKE,func(): mark(game.moped.position,"Мопед",true))
	if game.job>=0:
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

func action(side:VBoxContainer, caption:String, tint:Color, callback:Callable) -> Button:
	var btn:=Button.new()
	btn.text=caption
	btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size.y=36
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

func focus_point(at:Vector3) -> void:
	center=flat(at)
	refresh()

func mark(at:Vector3, caption:String, focus:=false) -> void:
	game.waypoint=at
	game.waypoint_name=caption
	if focus: center=flat(at)
	game.save_game()
	refresh()

func refresh() -> void:
	center=center.clamp(Vector2(-1480,-1480),Vector2(1480,1480))
	terrain.set_shader_parameter("center",center)
	terrain.set_shader_parameter("extent",MAP_SIZE/zoom)
	clear_button.disabled=not game.waypoint.is_finite()
	destination.text="Выберите место" if clear_button.disabled else game.waypoint_name
	detail.text="Расстояние по прямой" if clear_button.disabled else "%d м по прямой   /   высота %d м"%[roundi(player().distance_to(game.waypoint)),roundi(game.waypoint.y)]
	queue_redraw()

func select_at(point:Vector2) -> void:
	for i in hotzones.size():
		if hotzones[i].has_point(point):
			mark(spots[i][0],spots[i][1])
			return
	var coords:=unproject(point)
	if maxf(absf(coords.x),absf(coords.y))>1480:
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
	var north:=project(Vector3(0,0,-602))
	var south:=project(Vector3(0,0,518))
	draw_line(north,south,INK,maxf(4,10*zoom)+2)
	draw_line(north,south,Color("#e0d4b8"),maxf(4,10*zoom))
	draw_dashed_line(north,south,Color("#5d665f"),1,6)
	draw_line(project(Vector3(0,0,-347)),project(Vector3(299,0,-347)),Color("#cba36c"),maxf(2,7*zoom))
	if zoom>0.62:
		text_at(project(Vector3(60,0,-347))+Vector2(0,-11),"Сосновый гребень",Color("#dfce9e"),13)
	if game.waypoint.is_finite():
		draw_dashed_line(project(player()),project(game.waypoint),GOLD,2.4,6)
	hotzones.clear()
	var labels:Array[Rect2]=[]
	for spot in spots:
		var at:Vector3=spot[0]
		var pin:=project(at)
		if at.x<200:
			draw_line(pin,project(Vector3(0,0,at.z)),Color("#c6ae88"),maxf(1.5,2.5*zoom))
		var w:=ThemeDB.fallback_font.get_string_size(spot[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var point:=pin+Vector2(-w-19 if at.x<0 else 19,5)
		var box:=Rect2(point-Vector2(4,17),Vector2(w+8,22))
		var zone:=Rect2(pin-Vector2(8,8),Vector2(16,16))
		var show_label:=zoom>0.31
		for used in labels:
			if used.intersects(box): show_label=false
		if show_label:
			labels.append(box)
			zone=zone.merge(box)
			text_at(point,spot[1],GOLD if zone.has_point(cursor) else PAPER)
		hotzones.append(zone)
		draw_circle(pin,6,INK,true,-1,true)
		draw_circle(pin,4,GOLD,true,-1,true)
	if game.job>=0: ring(game.destination(),GOLD,12)
	if game.relay.stage in [1,2,3,4]: ring(game.relay.point(),Color("#da967b"),12)
	if not game.story.ending: ring(game.story.point(),Color("#9fdfff"),10)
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
		if maxf(absf(point.x),absf(point.y))<=1480:
			var height:=World.Hills.height(Vector3(point.x,0,point.y))
			text_at(Vector2(510,373),"X %d    Z %d    %d м"%[roundi(point.x),roundi(point.y),roundi(height)],PAPER,14)
