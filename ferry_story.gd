extends Node3D

const World := preload("res://world.gd")
const TITLE := "Голос переправы"
const BENCH := World.GARAGE + Vector3(-3.4,0,-5.7)
const ARCHIVE := World.Sites.POST + Vector3(-3.8,0,1.8)
const PIER := Vector3(280,0,-360)
const PLACES := [BENCH,ARCHIVE,PIER,BENCH,BENCH,PIER]
const TASKS := ["Прочитать письмо у радиостола в гараже","Найти позывной в архиве сельской почты","Снять приёмник у причального огня","Настроить приёмник на радиостоле в гараже","Погрузить оборудование у радиостола","Доставить оборудование к фонарю на причале"]
const PASSAGES := [
	"На конверте пятно машинного масла. «Ты ведь снова открываешь отцовский гараж? У переправы погас створный огонь. В туман с воды берег совсем пропадает. Отец оставил схему на почте, в ящике старых телеграмм. Нина, бывшая паромщица».",
	"Между квитанциями лежит карточка сеанса. «92,7 МГц. Берег вызывает борт. Если в ответ два коротких — это я, папа». Внизу поздняя приписка Нины: «Последний приёмник всё ещё в шкафу у причала».",
	"За дверцей шкафа сухо. Питание есть, но стрелка приёмника лежит на упоре. Блок крепится на двух барашках. Его можно увезти в гараж даже на мопеде.",
	"После чистки контактов стрелка ожила. Поверните ручку на частоту со старой карточки. На ней карандашом выведено «92,7 МГц».",
	"В динамике впервые слышно Нину: «Слышу тебя из лодки! Добавь аккумулятор из-под стола. В руках его до воды не донесёшь». Припаркуйте собранный пикап рядом и закрепите комплект в кузове.",
	"Нина ждёт на воде. «Раньше здесь горел длинный янтарный огонь для всех лодок. А когда возвращался твой отец, мы давали ему две коротких зелёных вспышки. Какой сигнал оставишь?»"
]
const ENDS := ["","На переправе горит длинный янтарный огонь. Нина передала расписание рыбакам, и вечерние лодки снова идут домой по створу.","Над водой вспыхивают два зелёных огня подряд. Нина узнаёт семейный позывной и отвечает с лодки. Так на переправе снова встречают своих."]
const PAY := 1150
var chapter := 0
var ending := 0
var cargo := Node3D.new()
var receiver := Node3D.new()
var letter: MeshInstance3D
var needle: MeshInstance3D
var lens := StandardMaterial3D.new()
var lantern := OmniLight3D.new()
var callsign := AudioStreamPlayer.new()
var pulse := 0.0

func build(world,truck) -> void:
	add_child(callsign)
	callsign.stream=preload("res://assets/ferry_callsign.wav")
	callsign.volume_db=-9
	world.solid(BENCH+Vector3(0,0.44,-0.58),Vector3(1.48,0.88,0.67),Color("#77624e"))
	world.box(self,BENCH+Vector3(0,0.91,-0.58),Vector3(1.59,0.09,0.72),Color("#a18863"))
	world.placard(self,BENCH+Vector3(0,0.68,-0.225),"РАДИОМАСТЕРСКАЯ",0.0039)
	letter=world.box(self,BENCH+Vector3(-0.49,0.967,-0.47),Vector3(0.31,0.012,0.21),Color("#f4dfae"))
	letter.rotation.y=0.16
	world.box(letter,Vector3(0.105,0.008,-0.06),Vector3(0.048,0.004,0.058),Color("#957453"))
	add_child(receiver)
	receiver.position=BENCH+Vector3(0.14,0.96,-0.58)
	world.box(receiver,Vector3(0,0.16,0),Vector3(0.61,0.32,0.34),Color("#536354"))
	world.box(receiver,Vector3(0,0.20,0.175),Vector3(0.48,0.097,0.012),Color("#c9bb8f"))
	for i in 12:
		world.box(receiver,Vector3(-0.202+0.036*i,0.19,0.184),Vector3(0.004,0.033,0.005),Color("#544c40"))
	needle=world.box(receiver,Vector3(-0.19,0.205,0.19),Vector3(0.012,0.074,0.007),Color("#b54838"))
	for x in [-0.20,0.20]:
		var knob: MeshInstance3D=world.cylinder(receiver,Vector3(x,0.083,0.19),0.05,0.05,0.042,Color("#383e3a"),16)
		knob.rotation.x=PI/2
	world.box(self,ARCHIVE+Vector3(-0.72,1.42,0),Vector3(0.26,0.57,0.81),Color("#786a57"))
	world.placard(self,ARCHIVE+Vector3(-0.573,1.45,0),"АРХИВ\nПЕРЕПРАВА",0.0035,PI/2)
	world.solid(PIER+Vector3(0,0.57,-0.70),Vector3(0.65,1.14,0.56),Color("#656f69"))
	world.placard(self,PIER+Vector3(0,0.80,-0.401),"ПЕРЕПРАВА\nРЕЛЕ № 3",0.0025)
	world.cylinder(self,PIER+Vector3(0,2.0,-0.70),0.115,0.085,2.1,Color("#52625f"),12)
	world.cylinder(self,PIER+Vector3(0,3.04,-0.70),0.27,0.27,0.10,Color("#444f4d"),24)
	var glass: MeshInstance3D=world.cylinder(self,PIER+Vector3(0,3.28,-0.70),0.21,0.21,0.42,Color.WHITE,32)
	glass.material_override=lens
	for i in 5:
		world.cylinder(self,PIER+Vector3(0,3.1+0.082*i,-0.70),0.219,0.219,0.012,Color("#8b8b77"),24)
	world.cylinder(self,PIER+Vector3(0,3.57,-0.70),0.30,0.05,0.17,Color("#566560"),24)
	add_child(lantern)
	lantern.position=PIER+Vector3(0,3.31,-0.70)
	lantern.omni_range=13
	truck.add_child(cargo)
	cargo.position=Vector3(0.45,0.93,1.16)
	world.box(cargo,Vector3.ZERO,Vector3(0.62,0.40,0.54),Color("#546458"))
	for x in [-0.21,0.21]:
		world.box(cargo,Vector3(x,0,0),Vector3(0.042,0.414,0.552),Color("#b99558"))
	world.placard(cargo,Vector3(0,0,0.278),"ПАРОМ",0.0027)
	restore({})

func restore(data: Dictionary) -> void:
	callsign.stop()
	chapter=clampi(int(data.get("chapter",0)),0,PLACES.size())
	ending=clampi(int(data.get("ending",1)),1,2) if chapter==PLACES.size() else 0
	refresh()

func refresh() -> void:
	letter.visible=chapter==0
	receiver.visible=chapter in [3,4]
	needle.position.x=0.093 if chapter>=4 else -0.19
	cargo.visible=chapter==5
	lantern.light_color=Color("#ffbc53") if ending==1 else Color("#81ffc0")
	lens.albedo_color=lantern.light_color.darkened(0.58) if ending else Color("#697d79")
	lens.emission=lantern.light_color
	lens.roughness=0.24
	advance(0)

func advance(dt: float) -> void:
	pulse=fmod(pulse+dt,3.6)
	var lit:=ending==1 and pulse<2.1 or ending==2 and (pulse<0.24 or pulse>0.54 and pulse<0.78)
	lantern.visible=lit
	lens.emission_enabled=lit

func point() -> Vector3:
	return PLACES[mini(chapter,PLACES.size()-1)]

func near(game) -> bool:
	return chapter<TASKS.size() and not game.driving and not game.riding and game.hunter.position.distance_to(point())<1.6

func journal() -> String:
	if ending:
		return TITLE+" • "+ENDS[ending]
	return TITLE+" • "+TASKS[chapter]+("  /  Частота на карточке: 92,7 МГц." if chapter in [2,3] else "")

func parked(game) -> bool:
	return game.shop.assembled() and absf(game.truck.speed)<0.2 and game.truck.position.distance_to(point())<9.0

func page(game) -> void:
	var step:=chapter
	game.hud.paragraph(PASSAGES[step])
	if step==3:
		for i in 3:
			game.hud.button(["90,2 МГц","92,7 МГц","97,2 МГц"][i],act.bind(game,step,i))
	elif step==5:
		if not parked(game):
			game.hud.paragraph("Подгоните пикап с оборудованием к шкафу и выйдите из кабины.")
		game.hud.button("Длинный янтарный • общий створ",act.bind(game,step,0),not parked(game))
		game.hud.button("Два зелёных • семейный позывной",act.bind(game,step,1),not parked(game))
	else:
		game.hud.button(["Взять письмо","Переписать карточку","Снять приёмник","","Закрепить комплект в кузове"][step],act.bind(game,step,0),step==4 and not parked(game))

func act(game, step: int, option: int) -> void:
	if game.hud.mode!="story" or chapter!=step or not near(game) or (step>=4 and not parked(game)):
		return
	if step==3 and option!=1:
		game.hud.paragraph("Только шорох эфира. Проверьте частоту на карточке.")
		return
	if step in [3,5]:
		callsign.play()
	if step==5:
		ending=1+option
		game.wallet.record(PAY,TITLE,game.clock)
	chapter+=1
	refresh()
	game.hud.hide_menu()
	game.hud.toast(TASKS[chapter] if ending==0 else ENDS[ending]+"  +$%d" % PAY)
	game.save_game()
