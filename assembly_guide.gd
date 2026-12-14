extends RefCounted

const Workshop := preload("res://workshop.gd")
const World := preload("res://world.gd")
const GROUPS := [[0,1],[2,3,4,5,6],[7,8,9,10,11,12,13,14]]
const TITLES := ["Блок и коленвал","Цилиндры и головка","Навесное оборудование","Жидкости","Первый запуск"]

var hints := true
var started := false
var marker: Label3D
var refresh_in := 0.0

func build(game) -> void:
	marker=game.world.placard(game,Vector3.ZERO,"▼",0.0037)
	marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate=Color("#ffd884")
	marker.outline_modulate=Color("#382a1b")
	marker.no_depth_test=true
	marker.hide()

func card(action: String, phase: int, image: int, title: String, instruction: String, point:=Vector3.INF) -> Dictionary:
	return {"action":action,"phase":phase,"image":image,"title":title,"instruction":instruction,"point":point}

func next(game) -> Dictionary:
	var shop:Workshop=game.shop
	var hood:Vector3=game.truck.to_global(Vector3(0,1.3,-1.67))
	var part: int=shop.held
	if part<0:
		part=-1
		# Prioritize installed parts so the marked bolt also matches the workshop's torque ring.
		for i in shop.PARTS.size():
			if shop.bolts[i]>=0 and shop.bolts[i]<shop.PARTS[i][2]:
				part=i
				break
		if part<0:
			for i in shop.PARTS.size():
				if shop.bolts[i]<0:
					part=i
					break
	var phase:=0 if part<=1 else (1 if part<=6 else 2)
	if game.riding or game.driving and not shop.assembled():
		return card("exit",phase,part,"Вернитесь к мотору","Остановитесь и нажмите F, чтобы выйти к пикапу.")
	if part>=0:
		if shop.held>=0:
			for dep in shop.PARTS[part][1]:
				if shop.bolts[dep]!=shop.PARTS[dep][2] and not (part==3 and dep==2 and shop.bolts[2]<0):
					return card("drop",phase,part,"Освободите руки","Q • положите деталь. Сначала установите и затяните деталь «%s»." % shop.PARTS[dep][0])
		if game.truck.hood.rotation.x<0.4:
			if shop.held!=-1:
				return card("drop",phase,part,"Сначала откройте капот","Q • положите предмет, чтобы открыть капот свободной рукой.")
			return card("hood",phase,part,"Откройте капот","Подойдите к передку пикапа. Наведите точку на капот и нажмите E.",hood)
		var title:String="№ %02d   %s"%[part+1,shop.PARTS[part][0]]
		if shop.bolts[part]>=0:
			if shop.held==-2:
				return card("bolt",phase,part,title,"E • затяните крепление %d из %d. Кольцо укажет следующее."%[shop.bolts[part]+1,shop.PARTS[part][2]],shop.bolt_point(part))
			if shop.held==-1:
				return card("wrench",phase,15,title,"Деталь на месте. Возьмите гаечный ключ по метке (E).",shop.wrench.global_position)
		if shop.held==-1:
			return card("take",phase,part,title,"Подойдите к метке. Наведите точку на деталь и нажмите E.",shop.bench[part].global_position)
		if shop.held<0:
			return card("drop",phase,part,title,"Q • положите предмет, чтобы взять следующую деталь.")
		if part in [2,3] and not shop.paired and shop.bolts[2]<0 and shop.bolts[3]<0:
			var other:=5-part
			return card("pair",phase,other,"Соедините поршни с шатунами","В руках %s. Наведите точку на %s по метке и нажмите E."%["шатуны" if part==2 else "поршни","поршни" if part==2 else "шатуны"],shop.bench[other].global_position)
		var instruction:="E • установите деталь в бирюзовое кольцо под капотом."
		if shop.paired and part==2:
			instruction="E • вставьте сборку в цилиндр %d из 4. Следом переместите прицел на новое кольцо."%(shop.inserted+1)
		return card("mount",phase,part,title,instruction,game.truck.to_global(shop.socket()))
	for i in 3:
		if (i<2 and shop.reservoirs[i]>=shop.PORTION) or (i==2 and game.fuel>=0.1):
			continue
		var title:String=shop.FLUIDS[i]+" • %d%% в системе"%roundi(game.fluid_level(i))
		if game.driving:
			return card("exit",3,16+i,title,"F • выйдите из кабины, чтобы залить жидкость.")
		if shop.canisters[i]<=0:
			return card("refill",3,16+i,title,"Магазин → касса → сервис. Пополните гаражные канистры за $45.",game.world.store.to_global(game.world.store.COUNTER))
		if game.truck.hood.rotation.x<0.4 and shop.held==-1:
			return card("hood",3,16+i,"Откройте капот","Наведите точку на капот и нажмите E.",hood)
		if shop.held==-1:
			return card("fluid",3,16+i,title,"E • возьмите отмеченную канистру.",shop.fluids[i].global_position)
		if shop.held==-3-i and game.truck.hood.rotation.x>0.4:
			return card("pour",3,16+i,title,"E • залейте порцию под капотом. Для запуска нужно по 25% масла и антифриза и немного бензина.",hood)
		return card("drop",3,16+i,title,"Q • поставьте предмет на землю и освободите руки.")
	if game.ignition:
		return card("running",4,-1,"Мотор работает","W • трогайтесь. Расписание заказов найдёте на складе перевозок.")
	if game.crank_left>0:
		return card("crank",4,-1,"Стартер крутится","Подождите, пока двигатель заведётся.")
	if game.wear>=0.97:
		return card("repair",4,-1,"Двигателю нужен ремонт","Откройте меню паузы и выберите эвакуацию в гараж.")
	if shop.held!=-1:
		return card("drop",4,-1,"Пора в кабину","Q • освободите руки перед посадкой.")
	if not game.driving:
		return card("seat",4,-1,"Пора в кабину","Подойдите к водительской двери и нажмите F.",game.truck.to_global(Vector3(-0.96,1.1,0)))
	return card("start",4,-1,"Первый запуск","I • включите зажигание и дождитесь запуска мотора.")

func update(game, dt:float) -> void:
	var visible_here:bool=hints and not started and game.target not in ["still","scrap"] and not game.riding and (game.driving or game.hunter.position.distance_to(World.GARAGE)<15)
	game.hud.guide_panel.visible=visible_here
	if not visible_here:
		marker.hide()
		refresh_in=0
		return
	refresh_in-=dt
	if refresh_in>0:
		return
	refresh_in=0.12
	var step:=next(game)
	game.hud.guide_title.text=TITLES[step.phase]+"   /   G • справочник"
	game.hud.guide_text.text=step.title+"\n"+step.instruction
	marker.visible=step.point.is_finite()
	if marker.visible:
		marker.position=step.point+Vector3.UP*(0.15 if step.action in ["bolt","mount"] else 0.24)

func page(game) -> void:
	var step:=next(game)
	var hud=game.hud
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",24)
	hud.content.add_child(line)
	if step.image>=0:
		var photo:=AtlasTexture.new()
		photo.atlas=preload("res://assets/parts_guide.jpg")
		photo.region=Rect2((step.image%5)*288,floori(step.image/5.0)*192,288,192)
		var picture:=TextureRect.new()
		picture.texture=photo
		picture.custom_minimum_size=Vector2(240,160)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(picture)
	var text:=VBoxContainer.new()
	line.add_child(text)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_child(hud.label("Этап %d из 5   •   %s"%[step.phase+1,TITLES[step.phase]],17,Color("#efad73")))
	text.add_child(hud.label(step.title,27))
	var instruction:Label=hud.label(step.instruction,21)
	instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.add_child(instruction)
	for i in GROUPS.size():
		var count:=0
		var names:=PackedStringArray()
		for id:int in GROUPS[i]:
			count+=int(game.shop.bolts[id]==Workshop.PARTS[id][2])
			names.append(Workshop.PARTS[id][0])
		hud.paragraph("%d. %s   ·   %d/%d\n%s"%[i+1,TITLES[i],count,GROUPS[i].size(),", ".join(names)])
	hud.paragraph("4. Жидкости   ·   масло %d%%   /   антифриз %d%%   /   бак %d%%\n5. В кабину — F. Зажигание — I."%[roundi(game.fluid_level(0)),roundi(game.fluid_level(1)),roundi(game.fluid_level(2))])
	hud.button("Подсказки у двигателя • "+("включены" if hints else "выключены"),func(): hints=not hints; refresh_in=0; game.save_game(); game.menu("guide"))
