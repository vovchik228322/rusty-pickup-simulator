extends Node3D

const World:=preload("res://world.gd")
const TITLE:="Нулевая ведомость"
const MAIL:=World.Sites.POST+Vector3(1.7,0,5.25)
const YARD:=Vector3(-43,0,-445)
const GOALS:=["Склад • дежурный диспетчер","Почта • получить пломбу","Лесопилка • пульт архива","Отключить сторожевые дроны","Склад • решить судьбу ведомости"]
const LETTER:="«Месяц возили лес, а в ведомости напротив наших фамилий нули. Оригинал остался в памяти весовой. Поможешь — рассчитаемся». Подпись: бригада ночной смены."
var stage:=0
var ending:=0
var drill:=false
var equipped:=false
var shield:=4
var hits:Array[int]=[0,0,0,0]
var drones:Array[Node3D]=[]
var weapon:=Node3D.new()
var flash:MeshInstance3D
var tracer:MeshInstance3D
var sound:=AudioStreamPlayer.new()
var tone:=StandardMaterial3D.new()
var hostile:=StandardMaterial3D.new()
var bolts:Array[Dictionary]=[]
var clock:=0.0
var next_shot:=1.5
var reload:=0.0
var shooter:=0
var console_lamp:MeshInstance3D
var flash_time:=0.0
var sparks:=MeshInstance3D.new()
var spark_time:=0.0
var rotors:Array[MeshInstance3D]=[]
var enemy_audio:=AudioStreamPlayer3D.new()

func light_material(mat:StandardMaterial3D,color:Color) -> void:
	mat.albedo_color=color
	mat.emission_enabled=true
	mat.emission=color
	mat.emission_energy_multiplier=1.6

func build(game) -> void:
	var world=game.world
	light_material(tone,Color("#66efdd"))
	light_material(hostile,Color("#ff7350"))
	world.solid(YARD+Vector3(-0.2,0.54,-1),Vector3(1.42,1.08,0.72),Color("#53645d"))
	world.box(self,YARD+Vector3(-0.2,1.18,-1),Vector3(1.5,0.23,0.8),Color("#777d69"))
	console_lamp=world.box(self,YARD+Vector3(-0.34,1.308,-0.98),Vector3(0.61,0.023,0.33),Color.WHITE)
	console_lamp.material_override=tone
	world.placard(self,YARD+Vector3(-0.2,1.04,-0.622),"ВЕСОВАЯ   04",0.0028)
	world.placard(self,YARD+Vector3(0,2.77,-2.05),"АРХИВ НОЧНОЙ СМЕНЫ",0.006)
	for x in [-1.4,1.4]:
		world.solid(YARD+Vector3(x,1.52,-2.14),Vector3(0.09,3.04,0.14),Color("#736c55"))
	world.box(self,YARD+Vector3(0,2.79,-2.12),Vector3(3.12,0.44,0.09),Color("#405650"))
	for offset:Vector3 in [Vector3(-7,0,-1),Vector3(-12,0,5),Vector3(-17,0,-9)]:
		for i in 3:
			var log_item:MeshInstance3D=world.cylinder(self,YARD+offset+Vector3(0,0.30+i*0.51,0),0.29,0.29,3.4,Color("#927657"),16)
			log_item.rotation.x=PI/2
		world.solid(YARD+offset+Vector3(0,0.68,0),Vector3(0.42,1.36,3.35),Color("#77664f"))
	# The scale deck, roof trusses and recorder hut mark the yard from the access road.
	world.box(self,YARD+Vector3(-16,0.024,-0.5),Vector3(10,0.035,4.4),Color("#797873"))
	for side in [-1,1]:
		world.box(self,YARD+Vector3(-16,0.054,side*2.15-0.5),Vector3(10.2,0.032,0.087),Color("#b09758"))
	var hut:=YARD+Vector3(-29,0,-6.8)
	world.solid(hut+Vector3.UP*1.6,Vector3(6.7,3.2,4.30),Color("#82745e"))
	world.box(self,hut+Vector3.UP*3.23,Vector3(7.2,0.17,4.9),Color("#474b45")).rotation.z=0.048
	world.facade_window(self,hut+Vector3(3.355,1.64,-0.82),1.68,1.2,PI/2)
	world.box(self,hut+Vector3(3.38,1.05,1.05),Vector3(0.10,2.1,1.1),Color("#53645d"))
	world.placard(self,hut+Vector3(3.45,2.68,-0.10),"ВЕСОВАЯ   № 4",0.0058,PI/2)
	for dx in [-28,-19]:
		for dz in [5,10]:
			world.solid(YARD+Vector3(dx,2.6,dz),Vector3(0.16,5.2,0.18),Color("#825f49"))
		world.box(self,YARD+Vector3(dx,5.13,7.5),Vector3(0.22,0.20,5.3),Color("#77756a"))
	for dz in [5,10]:
		world.box(self,YARD+Vector3(-23.5,4.94,dz),Vector3(9.3,0.34,0.18),Color("#a58456"))
		for j in 4:
			world.box(self,YARD+Vector3(-27+j*2.25,4.44,dz),Vector3(1.55,0.11,0.12),Color("#736e58")).rotation.z=0.69
	world.box(self,YARD+Vector3(-23.5,5.25,7.5),Vector3(10.0,0.16,6.0),Color("#474b45"))
	for i in 4:
		var bot:=Node3D.new()
		add_child(bot)
		drones.append(bot)
		world.cylinder(bot,Vector3.ZERO,0.35,0.25,0.24,Color("#505952"),12)
		var core:MeshInstance3D=world.cylinder(bot,Vector3(0,-0.115,0),0.18,0.23,0.16,Color.WHITE,16)
		core.material_override=hostile
		for side in [-1,1]:
			for end in [-1,1]:
				var pos:=Vector3(side*0.38,0.09,end*0.32)
				world.box(bot,pos*0.56,Vector3(0.45,0.083,0.065),Color("#a1a094")).rotation.y=-side*end*0.67
				var ring:=TorusMesh.new()
				ring.inner_radius=0.16
				ring.outer_radius=0.19
				ring.rings=20
				ring.ring_segments=6
				var rotor:=MeshInstance3D.new()
				rotor.mesh=ring
				rotor.position=pos
				rotor.material_override=world.material(Color("#444c45"))
				bot.add_child(rotor)
				rotors.append(world.box(bot,pos,Vector3(0.29,0.025,0.075),Color("#a78e64")))
	game.hands.add_child(weapon)
	weapon.position=Vector3(0.24,-0.22,-0.48)
	preload("res://engine_casting.gd").cover(world,weapon,Vector3.ZERO,Vector3(0.125,0.11,0.24),Color("#4f645d"))
	var barrel:MeshInstance3D=world.cylinder(weapon,Vector3(0,0,-0.115),0.042,0.038,0.23,Color("#4b5048"),20)
	barrel.rotation.x=PI/2
	for side in [-1,1]:
		world.box(weapon,Vector3(side*0.058,0.013,-0.115),Vector3(0.016,0.055,0.22),Color("#a49168"))
		for j in 4:
			world.box(weapon,Vector3(side*0.066,0.015,-0.03-j*0.036),Vector3(0.007,0.041,0.012),Color("#383f3d"))
	world.box(weapon,Vector3(0,0.060,0.046),Vector3(0.071,0.014,0.078),Color("#353e39"))
	for j in 3:
		world.box(weapon,Vector3(-0.02+j*0.019,0.068,0.045),Vector3(0.01,0.004,0.047),Color.WHITE).material_override=tone
	world.box(weapon,Vector3(0,-0.09,0.055),Vector3(0.078,0.16,0.085),Color("#423e36")).rotation.x=-0.16
	for z in [-0.12,-0.16,-0.20]:
		var coil:MeshInstance3D=world.cylinder(weapon,Vector3(0,0,z),0.052,0.052,0.022,Color.WHITE,16)
		coil.rotation.x=PI/2
		coil.material_override=tone
	flash=world.box(weapon,Vector3(0,0,-0.25),Vector3(0.068,0.068,0.10),Color.WHITE)
	flash.material_override=tone
	tracer=world.box(self,Vector3.ZERO,Vector3(0.038,0.038,1),Color.WHITE)
	tracer.material_override=tone
	tracer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flare:=SphereMesh.new()
	flare.radius=0.25
	flare.height=0.50
	flare.radial_segments=12
	flare.rings=5
	sparks.mesh=flare
	sparks.material_override=hostile
	add_child(sparks)
	sparks.hide()
	add_child(enemy_audio)
	enemy_audio.stream=preload("res://assets/pulse13.wav")
	enemy_audio.pitch_scale=0.58
	enemy_audio.unit_size=8.0
	enemy_audio.max_distance=50
	add_child(sound)
	sound.stream=preload("res://assets/pulse13.wav")
	sound.volume_db=-12
	var tag:MeshInstance3D=world.box(self,MAIL+Vector3(0,0.95,-0.5),Vector3(0.67,0.39,0.5),Color("#5c7168"))
	world.placard(tag,Vector3(0,0.01,0.26),"ДО ВОСТРЕБОВАНИЯ",0.0015)
	restore({})

func snapshot() -> Dictionary:
	return {"stage":stage,"ending":ending,"drill":drill,"hits":hits.duplicate(),"shield":shield,"equipped":equipped}

func restore(data:Dictionary) -> void:
	stage=clampi(int(data.get("stage",0)),0,5)
	ending=clampi(int(data.get("ending",0)),0,2)
	drill=bool(data.get("drill",false)) and stage==3 and ending>0
	shield=clampi(int(data.get("shield",4)),1,4)
	var damage:Array=data.get("hits",[])
	for i in 4:
		hits[i]=clampi(int(damage[i]),0,2) if i<damage.size() else 0
	equipped=bool(data.get("equipped",false)) and stage>=2
	clock=0
	reload=0
	flash_time=0
	next_shot=1.9
	clear_bolts()
	spark_time=0
	sparks.hide()
	tracer.hide()
	flash.hide()
	weapon.visible=equipped
	position_drones()

func clear_bolts() -> void:
	for bolt in bolts:
		bolt.node.queue_free()
	bolts.clear()

func point() -> Vector3:
	if stage==1: return MAIL
	if stage in [2,3,5]: return YARD
	return World.DEPOT

func near(game) -> bool:
	return not game.driving and not game.riding and game.hunter.position.distance_to(point())<(3.3 if stage in [0,4] else 2.1)

func journal() -> String:
	if stage==5:
		return TITLE+" • "+("Копия в эфире. Район услышал фамилии должников." if ending==1 else "Бригада получила свою кассу. Водители больше не выходят в неоплаченную смену.")+" На весовой доступна повторная смена."
	return TITLE+" • "+GOALS[stage]

func page(game) -> void:
	var hud=game.hud
	var step:=stage
	match step:
		0:
			hud.paragraph(LETTER)
			hud.button("Взять письмо бригады",apply_choice.bind(game,step,0))
		1:
			hud.paragraph("В ячейке лежат пломба с номером 047 и бирюзовый импульсник. В записке механик объясняет, что старые сторожевые дроны включатся, как только весовая начнёт читать ленту.")
			hud.button("Забрать пломбу и импульсник",apply_choice.bind(game,step,0))
		2,5:
			hud.paragraph("Закрепите пломбу на считывателе. Пока идёт чтение, отключайте дронов импульсником. ЛКМ — импульс, WASD — движение. Красные заряды можно обойти. Штабеля задерживают огонь." if step==2 else "Запасная лента осталась в весовой. Бригада платит $200 за каждую следующую защищённую смену.")
			hud.button("Включить считыватель" if step==2 else "Взяться за смену • $200",apply_choice.bind(game,step,0),game.shop.held!=-1)
			if game.shop.held!=-1: hud.paragraph("Сначала освободите руки клавишей Q.")
		4:
			hud.paragraph("В ленте два регистра. Если дать в эфир фамилии и суммы, весь район узнает, кто присвоил зарплату. Если сохранить платёжные номера в тайне, кассир сможет вернуть деньги бригаде уже сегодня. Диспетчер ждёт решения.")
			hud.button("Передать запись районному радио • $1350",apply_choice.bind(game,step,0))
			hud.button("Отдать оригинал кассиру бригады • $1150",apply_choice.bind(game,step,1))

func apply_choice(game,step:int,option:int) -> void:
	if game.hud.mode!="relay" or stage!=step or not near(game): return
	match stage:
		0,1: stage+=1
		2,5:
			if game.shop.held!=-1: return
			drill=stage==5
			stage=3
			equipped=true
			shield=4
			hits.fill(0)
			clock=0
			next_shot=2.2
			position_drones()
		4:
			ending=1+option
			game.wallet.record(1350 if option==0 else 1150,TITLE,game.clock)
			stage=5
		_: return
	game.hud.hide_menu()
	game.hud.toast(journal())
	game.save_game()

func toggle(game) -> void:
	if stage<2 or game.driving or game.riding or game.shop.held!=-1: return
	equipped=not equipped
	weapon.visible=equipped
	game.hud.toast("Импульсник • ЛКМ огонь" if equipped else "Импульсник убран")

func position_drones() -> void:
	for i in 4:
		var bot:=drones[i]
		bot.visible=stage==3 and hits[i]<2 and (i<2 or hits[0]+hits[1]==4)
		var phase:=clock*0.63+i*2.7
		bot.position=YARD+Vector3(-13-i*1.9+cos(phase)*2.1,2.7+0.68*sin(phase*1.4),-5.0+i*3.1+sin(phase)*2.25)
		bot.rotation=Vector3(0.13*sin(phase),phase,0.09*cos(phase))

func collision(game,a:Vector3,b:Vector3) -> Vector3:
	if a.distance_squared_to(b)<0.00001: return b
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b))
	return b if hit.is_empty() else hit.position

func fire(game) -> void:
	if not equipped or reload>0 or game.driving or game.riding or game.shop.held!=-1: return
	reload=0.23
	var eye:Vector3=game.camera.position
	var direction:Vector3=-game.camera.global_basis.z
	var end:=collision(game,eye,eye+direction*76)
	var best:=eye.distance_to(end)
	var target:=-1
	for i in drones.size():
		if not drones[i].visible: continue
		var delta:=drones[i].position-eye
		var along:=delta.dot(direction)
		var radial:=delta.length_squared()-along*along
		if radial>0.42 or along<0: continue
		var t:=along-sqrt(maxf(0,0.42-radial))
		if t>=0 and t<best:
			best=t
			target=i
	var origin:Vector3=weapon.to_global(Vector3(0,0,-0.24))
	var aim:=eye+direction*best
	end=collision(game,origin,aim)
	if target>=0 and end.distance_to(aim)<0.07:
		hits[target]+=1
		sparks.position=drones[target].position
		spark_time=0.18
		sparks.show()
		position_drones()
		if hits.min()==2:
			stage=5 if drill else 4
			if drill: game.wallet.record(200,"Смена на весовой",game.clock)
			game.hud.toast("Смена закрыта • +$200" if drill else "Запись уцелела. Отвезите ленту диспетчеру.")
			drill=false
			clear_bolts()
			equipped=false
		game.save_game()
	sound.play()
	flash_time=0.085
	if origin.distance_to(end)>0.02:
		tracer.position=(origin+end)*0.5
		tracer.look_at(end,Vector3.RIGHT if absf(direction.y)>0.97 else Vector3.UP)
		tracer.scale.z=origin.distance_to(end)
		tracer.show()

func pulse(game,bot:Node3D,at:Vector3) -> void:
	enemy_audio.position=bot.position
	enemy_audio.play()
	var node:=MeshInstance3D.new()
	var orb:=SphereMesh.new()
	orb.radius=0.19
	orb.height=0.38
	orb.radial_segments=12
	orb.rings=6
	node.mesh=orb
	node.material_override=hostile
	add_child(node)
	node.position=bot.position
	bolts.append({"node":node,"v":node.position.direction_to(at)*8.5,"life":4.0})

func interrupt_shift(game) -> void:
	stage=5 if drill else 2
	drill=false
	equipped=false
	shield=4
	clear_bolts()
	position_drones()
	game.hud.toast("Считывание прервано. Пломба цела • вернитесь к пульту, чтобы повторить.")
	game.save_game()

func advance(game,dt:float) -> void:
	reload=maxf(0,reload-dt)
	flash_time=maxf(0,flash_time-dt)
	if game.driving or game.riding or game.shop.held!=-1:
		equipped=false
	weapon.visible=equipped
	flash.visible=flash_time>0
	if flash_time==0: tracer.hide()
	if spark_time>0:
		spark_time=maxf(0,spark_time-dt)
		sparks.scale=Vector3.ONE*(0.6+7.0*(0.18-spark_time))
		sparks.visible=spark_time>0
	if stage!=3: return
	for blade in rotors: blade.rotation.y=fmod(blade.rotation.y+dt*47.0,TAU)
	var at:Vector3=game.hands.position-Vector3.UP*0.41
	if at.distance_to(YARD)>47 or game.driving or game.riding:
		interrupt_shift(game)
		return
	clock+=dt
	position_drones()
	next_shot-=dt
	if next_shot<=0:
		for i in 4:
			shooter=(shooter+1)%4
			if drones[shooter].visible:
				pulse(game,drones[shooter],at)
				break
		next_shot=1.35
	for i in range(bolts.size()-1,-1,-1):
		var shot:Dictionary=bolts[i]
		var a:Vector3=shot.node.position
		var b:=collision(game,a,a+Vector3(shot.v)*dt)
		var contact:=Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<0.53 if a.distance_to(b)>0.0001 else false
		shot.life-=dt
		if contact or shot.life<=0 or b.distance_to(a+Vector3(shot.v)*dt)>0.025:
			shot.node.queue_free()
			bolts.remove_at(i)
			if contact:
				shield-=1
				game.hud.toast("Попадание • щит %d/4"%shield)
				if shield<=0:
					interrupt_shift(game)
					return
		else:
			shot.node.position=b
