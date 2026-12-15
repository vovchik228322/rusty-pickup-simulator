extends Control

# A flying lap starts just north of the west junction. Time and the crossing
# fraction are simulated at the physics rate, independent of graphics settings.
const Hills:=preload("res://highlands.gd")
const TITLE:="Кубок «Снежное кольцо»"
const START:=1.5*PI+0.10
const SECTORS:=12
const CLASSES:=["Пикап","Мопед"]
const LIMITS:=[[240,180,148],[420,345,310]]
const MEDALS:=["Без медали","Бронза","Серебро","Золото"]
const PRIZES:=[[0,250,550,1000],[0,180,400,750]]
const MINT:=Color("#7ce7cd")
const GOLD:=Color("#ffc170")

var records:=[[],[]]
var active:=false
var category:=0
var sector:=0
var elapsed:=0.0
var penalty:=0.0
var splits:Array=[]
var previous:=Vector3.ZERO
var delta_text:=""
var off_track:=false
var arch:Node3D
var banner:Label3D
var pending_move:=false
var result:=""

func _ready() -> void:
	position=Vector2(952,467)
	size=Vector2(298,114)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

static func gate(index:int) -> Vector3:
	return Hills.circuit(START+TAU*(index%SECTORS)/SECTORS)

static func stamp(seconds:float) -> String:
	var cs:=roundi(seconds*100)
	return "%d:%02d.%02d"%[cs/6000,(cs/100)%60,cs%100]

static func rank_for(kind:int,time:float) -> int:
	if time<=0: return 0
	var level:=0
	for limit in LIMITS[kind]:
		if time<=limit: level+=1
	return level

func best(kind:int) -> float:
	return 0.0 if records[kind].is_empty() else records[kind].back()

func restore(saved) -> void:
	cancel()
	result=""
	records=[[],[]]
	if not saved is Array or saved.size()!=2: return
	for kind in 2:
		if not saved[kind] is Array or saved[kind].size()!=SECTORS: continue
		var last:=0.0
		for split in saved[kind]:
			if typeof(split) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(split) or split<=last: break
			last=split
			records[kind].append(last)
		if records[kind].size()!=SECTORS: records[kind].clear()

func page(game) -> void:
	var hud=game.hud
	if not result.is_empty(): hud.paragraph(result)
	if active:
		hud.paragraph(CLASSES[category]+"   /   "+("Ожидание старта" if sector==0 else "Сектор %02d / 12     %s"%[sector,stamp(elapsed)]))
		hud.button("Вернуться на трассу",hud.hide_menu)
		hud.button("Снять заявку",func(): cancel(); hud.hide_menu(); hud.toast("Заезд отменён"))
	else:
		var eligible:bool=(game.riding or game.driving) and game.job<0 and game.relay.stage!=3
		var button_text:="Заявиться"
		if game.riding or game.driving: button_text+="   •   "+CLASSES[int(game.riding)]
		hud.button(button_text,func(): enter(game),not eligible)
		if not eligible: hud.paragraph("Для участия сядьте на мопед или в пикап без активного заказа. Мопед стоит у гаража.")
		hud.button("Отметить старт на карте",func():
			game.waypoint=gate(0)
			game.waypoint_name="Старт кубка • P"
			game.hud.hide_menu()
			game.save_game())
	hud.paragraph("От сервиса «Запад» поверните на север. Пересеките старт с хода и пройдите 12 секторов по часовой стрелке. За каждую секунду вне трассы прибавляется 2 с. Выход из транспорта или игры завершает попытку.")
	for kind in 2:
		var pb:=best(kind)
		var heading:String=CLASSES[kind]+"     /     "+("Нет результата" if pb==0 else stamp(pb)+"   •   "+MEDALS[rank_for(kind,pb)])
		hud.content.add_child(hud.label(heading,19,GOLD))
		var entries:=PackedStringArray()
		for i in range(1,4):
			entries.append("%s   %s   $%d"%[MEDALS[i],stamp(LIMITS[kind][i-1]),PRIZES[kind][i]])
		hud.paragraph("       /       ".join(entries))
	hud.paragraph("За повышение медали выплачивается разница в призовых. На следующем круге сравнивайте время с личным рекордом на каждых воротах.")

func enter(game) -> bool:
	if active or not (game.driving or game.riding) or game.job>=0 or game.relay.stage==3: return false
	category=int(game.riding)
	previous=game.moped.position if category==1 else game.truck.position
	splits=[]
	elapsed=0.0
	penalty=0.0
	delta_text=""
	result=""
	off_track=false
	sector=0
	active=true
	build_arch(game.world)
	move_arch()
	game.hud.hide_menu()
	game.hud.toast("Старт с хода • от западного сервиса на север")
	show()
	return true

func cancel() -> void:
	active=false
	hide()
	if is_instance_valid(arch):
		arch.hide()
		arch.queue_free()
	arch=null

func build_arch(world) -> void:
	arch=Node3D.new()
	world.add_child(arch)
	arch.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ink:=Color("#173438")
	var snow:=Color("#f5f0db")
	var orange:=Color("#eb612a")
	for side in [-1,1]:
		var x:float=5.42*side
		world.box(arch,Vector3(x,2.4,0),Vector3(0.24,4.8,0.28),orange)
		world.box(arch,Vector3(x,0.36,0),Vector3(0.59,0.72,0.6),ink)
		for y in [1.0,1.55,2.1,2.65]:
			world.box(arch,Vector3(x,y,0),Vector3(0.25,0.28,0.29),snow)
		world.box(arch,Vector3(x+side*0.49,3.8,0),Vector3(0.77,2.1,0.06),orange)
	world.box(arch,Vector3(0,4.57,0),Vector3(11.1,1.02,0.24),ink)
	world.box(arch,Vector3(0,5.12,0),Vector3(11.18,0.09,0.26),orange)
	for i in 32:
		var x:=(i-15.5)*0.32
		for row in 2:
			var paint:=snow if (i+row)%2==0 else ink
			world.box(arch,Vector3(x,0.027,row*0.32),Vector3(0.32,0.009,0.32),paint)
			if absf(x)>3.3:
				world.box(arch,Vector3(x,4.42+row*0.32,0.13),Vector3(0.32,0.32,0.025),paint)
	banner=world.placard(arch,Vector3(0,4.57,0.135),"",0.018)
	banner.modulate=GOLD
	banner.outline_size=3
	preload("res://mesh_batches.gd").pack(arch)

func move_arch() -> void:
	pending_move=false
	arch.position=gate(sector)
	arch.rotation.y=-START-TAU*sector/SECTORS-PI/2
	banner.text="СТАРТ" if sector==0 else ("ФИНИШ" if sector==SECTORS else "СЕКТОР   %02d"%sector)

# A dot product against the gate plane rejects reverse passes. Interpolating
# the intersection catches a fast vehicle that never lands on the stripe.
static func crossing(from:Vector3,to:Vector3,center:Vector3) -> float:
	var normal:=center.cross(Vector3.UP).normalized()
	var a:=(from-center).dot(normal)
	var b:=(to-center).dot(normal)
	if a>=0.0 or b<0.0: return -1
	var fraction:=a/(a-b)
	if from.lerp(to,fraction).distance_squared_to(center)>5.2*5.2: return -1
	return fraction

func advance(game,dt:float) -> void:
	if not active: return
	var at:Vector3=game.moped.position if category==1 else game.truck.position
	var seated:bool=game.riding if category==1 else game.driving
	if not seated or at.distance_squared_to(previous)>100:
		cancel()
		game.hud.toast("Заезд прерван • P для новой попытки")
		return
	if pending_move and at.distance_squared_to(arch.position)>20*20: move_arch()
	var fraction:=crossing(previous,at,gate(sector))
	previous=at
	off_track=sector>0 and absf(Hills.radius(at)-Hills.RING)>6.0
	if sector>0:
		if off_track: penalty+=dt*2
		elapsed+=dt*(3 if off_track else 1)
	queue_redraw()
	if fraction<0: return
	if sector==0:
		elapsed=dt*(1.0-fraction)
	else:
		var split:=elapsed-dt*(1.0-fraction)
		splits.append(split)
		if best(category)>0:
			delta_text="%+.2f с к рекорду"%(split-records[category][sector-1])
		if sector==SECTORS:
			finish(game)
			return
	sector+=1
	pending_move=true

func finish(game) -> void:
	var lap:float=splits.back()
	var pb:=best(category)
	var medal:=rank_for(category,lap)
	var award:=maxi(0,PRIZES[category][medal]-PRIZES[category][rank_for(category,pb)])
	if award>0: game.wallet.record(award,"Кубок • "+CLASSES[category]+" • "+MEDALS[medal],game.clock)
	result="%s  •  %s  •  %s"%[CLASSES[category],stamp(lap),MEDALS[medal]]
	if pb==0 or lap<pb:
		records[category]=splits.duplicate()
		result+="  •  Рекорд!"
	if award>0: result+="  +$%d"%award
	cancel()
	game.hud.toast(result)
	game.save_game()

func _draw() -> void:
	var font:=ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0c2129ea"))
	draw_rect(Rect2(0,0,4,size.y),GOLD)
	var label:="СТАРТ С ХОДА" if sector==0 else "СЕКТОР   %02d / 12"%sector
	draw_string(font,Vector2(17,24),label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,GOLD)
	draw_string(font,Vector2(197,24),"P  •  КУБОК",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#9db2b1"))
	draw_string(font,Vector2(17,57),stamp(elapsed),HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color.WHITE)
	if penalty>0:
		draw_string(font,Vector2(168,55),"+%.1f с"%penalty,HORIZONTAL_ALIGNMENT_LEFT,-1,18,GOLD)
	var hint:="На север от сервиса" if sector==0 else "По часовой стрелке"
	if not delta_text.is_empty(): hint=delta_text
	if off_track: hint="Вернитесь на трассу!"
	draw_string(font,Vector2(17,84),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD if off_track else MINT)
	for i in SECTORS:
		draw_rect(Rect2(17+22*i,97,19,5),MINT if i<splits.size() else (GOLD if i+1==sector else Color("#405964")))
