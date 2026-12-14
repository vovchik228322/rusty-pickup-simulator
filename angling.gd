extends Node3D

enum { IDLE, WAIT, BITE, REEL }
var state:=IDLE
var timer:=0.0
var elapsed:=0.0
var tension:=0.0
var progress:=0.0
var last_press:=false
var species:=0
var rng:=RandomNumberGenerator.new()
var rod:=Node3D.new()
var float_marker:=Node3D.new()
var thread_mesh:MeshInstance3D
var ripples:MeshInstance3D
var shaft:MeshInstance3D
var card:=Node3D.new()
var caption:Label3D
var landed:=Node3D.new()
var tail:=Node3D.new()
var body:MeshInstance3D
var flash:=0.0
var length_scale:=1.0
var splash:=AudioStreamPlayer.new()

func build(world) -> void:
	hide()
	rng.randomize()
	add_child(rod)
	add_child(float_marker)
	var cork:=Color("#ce9d63")
	var brass:=Color("#f9bb59")
	var dark:=Color("#213133")
	shaft=world.cylinder(rod,Vector3(0,0,-1.03),0.019,0.007,2.06,dark,12)
	shaft.rotation.x=-PI/2
	for section in [[0.08,0.36,cork],[0.28,0.05,brass],[0.33,0.05,dark],[0.385,0.05,brass]]:
		world.cylinder(rod,Vector3(0,0,-section[0]),0.028,0.028,section[1],section[2],16).rotation.x=PI/2
	for i in 5:
		world.cylinder(rod,Vector3(0,0,-0.48-i*0.39),0.020-i*0.002,0.020-i*0.002,0.032,brass).rotation.x=PI/2
	world.cylinder(rod,Vector3(0,-0.07,-0.12),0.072,0.072,0.057,dark,18).rotation.z=PI/2
	world.cylinder(rod,Vector3(-0.032,-0.07,-0.12),0.048,0.048,0.013,brass,18).rotation.z=PI/2
	world.cylinder(float_marker,Vector3.ZERO,0.05,0.08,0.18,Color("#fff6e6"),16)
	world.cylinder(float_marker,Vector3.UP*0.145,0.08,0.035,0.12,Color("#ff521e"),16)
	world.cylinder(float_marker,Vector3.UP*0.24,0.021,0.021,0.10,Color("#fff3a7"))
	thread_mesh=world.cylinder(self,Vector3.ZERO,0.005,0.005,1,Color("#ffefc5"),6)
	ripples=MeshInstance3D.new()
	var wave:=TorusMesh.new()
	wave.inner_radius=0.46
	wave.outer_radius=0.50
	wave.ring_segments=8
	ripples.mesh=wave
	ripples.material_override=world.material(Color("#a6dadc"))
	add_child(ripples)

	# A brief display of the landed fish, including a separate moving tail.
	get_parent().add_child(card)
	card.add_child(landed)
	card.hide()
	for edge in [false,true]:
		var surface:MeshInstance3D=world.box(card,Vector3(0,0.205 if edge else 0,-0.094),Vector3(0.86,0.009 if edge else 0.41,0.003),Color.WHITE)
		var ink:=StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color=Color("#efb978") if edge else Color("#132721")
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface.material_override=ink
	caption=world.placard(card,Vector3(0,-0.131,-0.070),"",0.00155)
	caption.modulate=Color("#ffcc8a")
	caption.outline_size=0
	landed.position=Vector3(0.026,0.033,0)
	body=oval(world,landed,Vector3.ZERO,Vector3(0.42,0.135,0.095),Color.WHITE)
	oval(world,landed,Vector3(0.026,-0.036,0),Vector3(0.32,0.075,0.09),Color("#ddd5ad"))
	oval(world,landed,Vector3(-0.02,0.054,0),Vector3(0.21,0.073,0.016),Color("#445342")).rotation.z=0.25
	landed.add_child(tail)
	tail.position.x=-0.176
	for side in [-1,1]:
		oval(world,tail,Vector3(-0.05,side*0.026,0),Vector3(0.137,0.044,0.021),Color("#b85e36")).rotation.z=-side*0.56
		oval(world,landed,Vector3(0.157,0.016,side*0.032),Vector3.ONE*0.028,brass)
		oval(world,landed,Vector3(0.158,0.017,side*0.04),Vector3.ONE*0.018,dark)
		oval(world,landed,Vector3(0.033,-0.024,side*0.046),Vector3(0.089,0.031,0.014),Color("#de823b")).rotation.z=0.49
		for i in 5:
			oval(world,landed,Vector3(0.084-i*0.042,0.026,float(side)*(0.042-absf(i-2)*0.002)),Vector3(0.013,0.064,0.009),Color("#36463e")).rotation.z=-0.22
	add_child(splash)
	splash.stream=water_sound()

func oval(world,parent:Node3D,at:Vector3,size:Vector3,hue:Color) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	var shape:=SphereMesh.new()
	shape.radial_segments=18
	shape.rings=9
	piece.mesh=shape
	piece.scale=size
	piece.position=at
	piece.material_override=world.material(hue)
	parent.add_child(piece)
	return piece

func water_sound() -> AudioStreamWAV:
	var wave:=AudioStreamWAV.new()
	wave.mix_rate=22050
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var pcm:=PackedByteArray()
	pcm.resize(17640)
	var noise:=RandomNumberGenerator.new()
	noise.seed=809
	var sample:=0.0
	for i in 8820:
		var t:=float(i)/22050.0
		sample=lerpf(sample,noise.randf_range(-1,1),0.32)
		var pulse:=sin(TAU*(190*t+790*t*t))*exp(-19*t)
		pcm.encode_s16(i*2,int(12500*(sample*exp(-8*t)+pulse*0.56)*minf(1.0,t*125)))
	wave.data=pcm
	return wave

func show_fish(game,grams:int) -> void:
	length_scale=clampf(0.67+grams/3200.0,0.8,1.35)
	body.material_override=game.world.material([Color("#788848"),Color("#909e86"),Color("#526f52")][species])
	flash=2.35
	caption.text="%s   /   %d г"%[game.work.FISH[species].to_upper(),grams]
	card.show()
	splash.pitch_scale=0.8
	splash.play()

func present(game,dt:float) -> void:
	if flash<=0: return
	flash=maxf(0,flash-dt)
	card.visible=flash>0 and not game.driving and not game.riding
	if not card.visible: return
	card.global_transform=game.camera.global_transform
	card.position=game.camera.to_global(Vector3(0,0.19,-0.71))
	card.scale=Vector3.ONE*maxf(0.03,minf(1.0,flash*4.0))
	landed.rotation=Vector3.ZERO
	landed.rotate_object_local(Vector3.BACK,0.085*sin(flash*11))
	landed.scale=Vector3.ONE*length_scale
	tail.rotation.y=0.65*sin(flash*21)

func cast(game) -> bool:
	if not game.work.here(game,"bank") or game.work.basket.size()>=game.work.capacity(): return false
	flash=0.0
	card.hide()
	state=WAIT
	elapsed=0.0
	progress=0.0
	tension=0.0
	last_press=game.down(KEY_E)
	timer=rng.randf_range(2.4,5.0)*(0.72 if game.work.tackle else 1.0)
	var roll:=rng.randf()
	species=(0 if roll<0.24 else (1 if roll<0.70 else 2)) if game.work.tackle else (0 if roll<0.56 else (1 if roll<0.88 else 2))
	game.yaw=-1.98
	game.pitch=-0.20
	game.hud.hide_menu()
	game.hud.time_left=0
	show()
	draw_rig(game)
	return true

func stop(game,notice:String) -> void:
	state=IDLE
	hide()
	if not notice.is_empty(): game.hud.toast(notice)

func advance(game,dt:float,pressed:bool) -> void:
	if not game.work.hands_free(game) or game.hunter.position.distance_to(game.work.BANK)>2.6:
		stop(game,"Леска смотана")
		return
	elapsed+=dt
	timer-=dt
	match state:
		WAIT:
			if timer<=0:
				state=BITE
				splash.pitch_scale=1.35
				splash.play()
				timer=1.65
		BITE:
			if timer<=0:
				stop(game,"Ушла! При поклёвке нажмите E")
				return
			if pressed and not last_press:
				state=REEL
				tension=0.38
				progress=0.0
		REEL:
			var pull:=0.1*sin(elapsed*4)+0.065*species
			tension+=dt*((0.49 if pressed else -0.63)+pull)
			if tension>=1.0 or tension<=0:
				stop(game,"Леска оборвалась • отпускайте E раньше" if tension>=1 else "Рыба сошла • леска провисла")
				return
			if pressed and tension>0.15:
				progress+=dt*(0.56-species*0.065)
			if progress>=1.0:
				var grams:=rng.randi_range([320,790,1460][species],[890,1700,2900][species])
				game.work.basket.append([species,grams])
				show_fish(game,grams)
				stop(game,"%s • %d г    /    Садок %d из %d"%[game.work.FISH[species],grams,game.work.basket.size(),game.work.capacity()])
				game.save_game()
				return
	last_press=pressed
	draw_rig(game)

func draw_rig(game) -> void:
	var direction:=Basis(Vector3.UP,game.yaw)
	rod.position=game.hunter.position+direction*Vector3(0.17,1.18,-0.38)
	rod.rotation=Vector3(0.08+tension*0.24+0.025*sin(elapsed*3),game.yaw+0.03,0)
	var tip:=rod.to_global(Vector3.FORWARD*2.06)
	var bob:=0.095+sin(elapsed*4)*0.024
	if state==BITE: bob-=0.17+0.09*sin(elapsed*20)
	var at:=Vector3(291.5-4.1*progress,bob,-360.9+0.4*sin(elapsed*1.6))
	var flight:=clampf(elapsed/0.55,0,1)
	float_marker.position=tip.lerp(at,flight)+Vector3.UP*1.5*sin(flight*PI)
	var line:=float_marker.position-tip
	thread_mesh.visible=line.length()>0.01
	if thread_mesh.visible:
		thread_mesh.position=tip+line*0.5
		thread_mesh.quaternion=Quaternion(Vector3.UP,line.normalized())
		thread_mesh.scale.y=line.length()
	ripples.visible=flight>=1
	ripples.position=Vector3(at.x,0.065,at.z)
	var wave:=0.54+fposmod(elapsed*(2.5 if state==BITE else 0.6),1.0)
	ripples.scale=Vector3(wave,0.6,wave)

func display(game) -> void:
	game.hud.objective.text="Садок  %d / %d    •    Q убрать удочку"%[game.work.basket.size(),game.work.capacity()]
	match state:
		WAIT: game.hud.prompt.text="Следите за поплавком   •   отпустите E"
		BITE: game.hud.prompt.text="Клюёт!   Нажмите E"
		REEL:
			game.hud.prompt.text="Подтянуто %d%%    •    %s"%[int(progress*100),"Отпустите E" if tension>0.71 else "Держите E"]
			game.work.gauge(tension,0.16,0.84,"Слабина                 Натяжение лески                 Обрыв")
