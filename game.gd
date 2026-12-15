extends Node3D

const World := preload("res://world.gd")
const Moped := preload("res://moped.gd")
const Pickup := preload("res://pickup.gd")
const Workshop := preload("res://workshop.gd")
const Hud := preload("res://hud.gd")
const SAVE := "user://rusty-save.json"
const START := Vector3(21.6, 0, 4.25)
const JOBS := preload("res://contracts.gd").LIST

var world := World.new()
var truck := Pickup.new()
var moped := Moped.new()
var tracks:=preload("res://snow_tracks.gd").new()
var guide := preload("res://assembly_guide.gd").new()
var shop := Workshop.new()
var hud := Hud.new()
var cup := preload("res://winter_cup.gd").new()
var video := preload("res://video_settings.gd").new()
var camera := Camera3D.new()
var previous_view := -1
var hands := Node3D.new()
var relay:=preload("res://relay_job.gd").new()
var story := preload("res://ferry_story.gd").new()
var follow := preload("res://follow_view.gd").new()
var weather := preload("res://weather.gd").new()
var hunter := Node3D.new()
var yaw := PI
var pitch := -0.22
var lift := 0.0
var jump_speed := 0.0
var driving := false
var ignition := false
var riding := false
var crank_left := 0.0
var manual := false
var gear := 1
var clutch := 1.0
var rpm := 750.0
var fuel := 0.0
var heat := 20.0
var wear := 0.0
const Wallet := preload("res://wallet.gd")
var wallet := Wallet.new()
var work := preload("res://side_jobs.gd").new()
var money: int:
	get: return wallet.balance
	set(value): wallet.balance=maxi(value,0)
var cab:=preload("res://taxi_shift.gd").new()
var private_time:=0.0
var props := preload("res://contract_props.gd").new()
var repair_time := 0.0
var last_gate_position := Vector3.ZERO
var stage := 0
var glass_condition := 1.0
var job_seconds := 0.0
var papers: Node3D
var sanding_panel: MeshInstance3D
var job := -1
var completed := 0
var owned: Array[bool] = []
var installed: Array[bool] = []
var target := ""
var target_id := -1
var target_name := ""
var session := false
var save_timer := 0.0
var clock := 0.19
var residents := preload("res://residents.gd").new()
var life := preload("res://daily_life.gd").new()
var radio := preload("res://radio.gd").new()
var beacon: Node3D
var save_path := SAVE
var waypoint:=Vector3.INF
var waypoint_name:=""

func _ready() -> void:
	owned.resize(Workshop.UPGRADES.size())
	installed.resize(Workshop.UPGRADES.size())
	add_child(world)
	world.build()
	add_child(truck)
	truck.build(world)
	add_child(moped)
	moped.build(world)
	add_child(tracks)
	add_child(hunter)
	hunter.position = START
	add_child(camera)
	camera.current = true
	camera.far = 2700
	camera.fov = 78
	add_child(shop)
	add_child(hands)
	shop.build(world, truck, hands)
	add_child(hud)
	hud.build()
	hud.hud.add_child(cup)
	add_child(video)
	video.build(self)
	guide.build(self)
	add_child(residents)
	residents.build(world)
	world.people = residents.people
	add_child(work)
	work.build(self)
	add_child(life)
	life.build(world,hands)
	add_child(radio)
	beacon = Node3D.new()
	add_child(beacon)
	world.cylinder(beacon, Vector3(0, 0.018, 0), 2.45, 2.45, 0.026, Color("#e8a952"), 24)
	var flag := world.placard(beacon, Vector3(0, 2.45, 0), "◆", 0.023)
	flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	papers = Node3D.new()
	beacon.add_child(papers)
	world.box(papers, Vector3(0,0.42,0), Vector3(0.65,0.84,0.55), Color("#926f4e"))
	world.box(papers, Vector3(0,0.86,0), Vector3(0.30,0.04,0.39), Color("#eedfbd"))
	world.box(papers, Vector3(0,0.89,-0.13), Vector3(0.15,0.02,0.04), Color("#495653"))
	beacon.hide()
	add_child(props)
	props.build(world,truck,beacon)
	add_child(story)
	story.build(world,truck)
	add_child(relay)
	relay.build(self)
	add_child(weather)
	weather.build(world)
	add_child(follow)
	follow.build(self)
	update_camera()
	reset_physics_interpolation()
	menu("main")

func down(code: Key) -> bool:
	return Input.is_physical_key_pressed(code)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and hud.mode.is_empty():
		if follow.enabled and not driving and not riding and down(KEY_ALT):
			follow.orbit_offset.x=wrapf(follow.orbit_offset.x-event.relative.x*0.004,-PI,PI)
			follow.orbit_offset.y=clampf(follow.orbit_offset.y-event.relative.y*0.003,-0.8,0.8)
			return
		yaw -= event.relative.x * 0.0024
		pitch = clampf(pitch - event.relative.y * 0.0024, -1.32, 1.10)
		if (driving or riding) and not follow.enabled:
			yaw = clampf(yaw, -1.72, 1.72)
	if event is InputEventMouseButton and event.pressed and hud.mode.is_empty():
		if event.button_index == MOUSE_BUTTON_LEFT:
			if relay.equipped:
				relay.fire(self)
			else:
				interact()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			secondary()
	if event is InputEventKey and event.pressed and not event.echo:
		key(event.physical_keycode)

func key(code: Key) -> void:
	if code==KEY_F3 and hud.mode.is_empty():
		video.toggle_meter()
		return
	if hud.mode=="privacy":
		if code==KEY_ESCAPE: finish_private(false)
		return
	if (hud.mode=="cup" and code==KEY_P) or (hud.mode in ["wallet","ledger"] and code==KEY_N) or (hud.mode=="guide" and code==KEY_G) or (hud.mode=="map" and code==KEY_M):
		hud.hide_menu()
		return
	if code == KEY_ESCAPE:
		if hud.mode.is_empty():
			save_game()
			menu("pause")
		elif hud.mode == "confirm":
			menu("main")
		elif hud.mode == "video":
			menu("settings")
		elif hud.mode == "settings":
			menu("pause" if session else "main")
		elif session and hud.mode != "main":
			hud.hide_menu()
		return
	if not hud.mode.is_empty():
		return
	if work.fishing() and code in [KEY_Q,KEY_F,KEY_E,KEY_1,KEY_B,KEY_C,KEY_SPACE,KEY_BACKSPACE]:
		if code==KEY_Q: work.stop_fishing(self,"Снасть убрана")
		return
	match code:
		KEY_P: menu("cup")
		KEY_N: menu("wallet")
		KEY_1: relay.toggle(self)
		KEY_T:
			if cup.active: hud.toast("Сначала завершите заезд • P")
			elif driving and truck.ground_speed()<=cab.STOP_SPEED: menu("cab")
			elif driving: hud.toast("Остановитесь, чтобы ответить диспетчеру")
		KEY_X:
			if driving: hud.toast(truck.screen.toggle())
		KEY_V:
			follow.enabled=not follow.enabled
			if not follow.enabled and (driving or riding):
				yaw=clampf(wrapf(yaw,-PI,PI),-1.72,1.72)
			update_camera()
			save_game()
		KEY_B: use_supply("beer")
		KEY_C: use_supply("smoke")
		KEY_U:
			if not driving and not riding:
				hud.toast("Удерживайте U • мочевой пузырь %d%%" % int(life.bladder))
		KEY_E: interact()
		KEY_F: seat()
		KEY_I: start_engine()
		KEY_L:
			if riding:
				moped.beam.visible = not moped.beam.visible
				return
			var enabled: bool = not truck.headlights[0].visible
			for lamp in truck.headlights:
				lamp.visible = enabled
			hud.toast("Фары включены" if enabled else "Фары выключены")
		KEY_H:
			if driving:
				horn()
		KEY_Q: drop_item()
		KEY_K: sand_body()
		KEY_Z:
			if manual and driving:
				gear = maxi(1, gear - 1)
		KEY_R:
			if manual and driving:
				gear = mini(4, gear + 1)
		KEY_SPACE:
			if not driving and not riding and is_zero_approx(lift):
				jump_speed = 4.5
		KEY_G: menu("guide")
		KEY_J: menu("journal")
		KEY_M: menu("map")
		KEY_TAB, KEY_Y: menu("inventory")
		KEY_BACKSPACE:
			if not driving and not riding and hunter.position.distance_to(truck.position) > 160:
				hunter.position = truck.position + Vector3(2.4, 0, 0)
			else:
				hud.toast("Используйте эвакуацию в меню паузы")

func _physics_process(dt: float) -> void:
	if session and hud.mode=="privacy":
		private_time-=dt
		if private_time<=0: finish_private(true)
		return
	if not session or not hud.mode.is_empty():
		return
	if riding:
		moped.ride(dt, float(down(KEY_W)) - float(down(KEY_S)), float(down(KEY_D)) - float(down(KEY_A)), down(KEY_SPACE), truck,weather.wetness)
		tracks.advance(moped,true)
	elif driving:
		var throttle := float(down(KEY_W)) - float(down(KEY_S))
		var turn := float(down(KEY_D)) - float(down(KEY_A))
		drive_step(dt, throttle, turn, down(KEY_SPACE),down(KEY_SHIFT))
		tracks.advance(truck,false)
	else:
		walk_step(dt)
	if not driving:
		truck.suspension.advance(truck,dt,0,0,truck.payload)
	tick_engine(dt)
	world.traffic.populate(dt,truck.position if driving else (moped.position if riding else hunter.position),camera,truck,moped)
	world.traffic.advance(dt,truck,moped,hunter.position,not riding and not driving)
	props.advance(dt)
	world.sites.advance(dt)
	residents.advance(dt, hunter.position, truck, moped)
	tick_contract(dt)
	if cup.active: cup.advance(self,dt)
	life.advance(dt,hunter.position + Vector3.UP * lift,yaw,down(KEY_U) and not driving and not riding)
	advance_clock(dt/1080.0)
	work.advance(self,dt,down(KEY_E))
	story.advance(dt)
	weather.advance(dt)
	truck.screen.advance(dt,0.0 if weather.under_roof(truck.position) else weather.air.y,truck.speed)
	world.update_daylight(clock,weather.air.x,weather.air.z)
	update_camera(dt)
	relay.advance(self,dt)
	weather.render_weather(self)
	choose_target()
	update_hud()
	guide.update(self,dt)
	save_timer += dt
	if save_timer >= 12.0:
		save_timer = 0.0
		save_game()

func advance_clock(delta: float) -> void:
	var midnight:=fposmod(clock+0.25,1.0)+delta>=1.0
	clock=fposmod(clock+delta,1.0)
	if midnight:
		wallet.next_day()
		work.new_day()
		hud.toast("День %d • новый спрос и заказ дня в кошельке (N)"%wallet.day)
		save_game()

func walk_step(dt: float) -> void:
	var movement := Vector3(float(down(KEY_D)) - float(down(KEY_A)), 0, float(down(KEY_S)) - float(down(KEY_W)))
	var pace := 2.15 if down(KEY_CTRL) else (7.4 if down(KEY_SHIFT) else 4.9)
	var step := movement.normalized().rotated(Vector3.UP, yaw) * pace * dt
	var next := hunter.position + step
	if can_walk(next):
		hunter.position = next
	elif can_walk(hunter.position + Vector3(step.x, 0, 0)):
		hunter.position.x += step.x
	elif can_walk(hunter.position + Vector3(0, 0, step.z)):
		hunter.position.z += step.z
	hunter.position.y = World.Hills.height(hunter.position)
	if lift > 0 or jump_speed > 0:
		jump_speed -= 10.4 * dt
		lift = maxf(lift + jump_speed * dt, 0)
		if lift == 0:
			jump_speed = 0

func can_walk(at: Vector3) -> bool:
	if world.blocked(at, 0.24):
		return false
	var local := truck.to_local(at)
	var bike := moped.to_local(at)
	return (absf(local.x) > 1.05 or absf(local.z) > 2.48) and (absf(bike.x) > 0.46 or absf(bike.z) > 1.09)

func drive_step(dt: float, throttle: float, turn: float, handbrake: bool, service_brake:=false) -> void:
	# The stock four-speed box is unchanged. The tuned engine pulls longer
	# ratios and can hold a higher redline before the automatic upshift.
	var intake:=int(installed[0])
	var turbo:=int(installed[4])
	var header:=int(installed[7])
	var tune:=0.14*intake+0.20*turbo+0.08*header
	var ratio:=1.0+tune
	var shift:=8.0*ratio
	if not manual:
		var previous_gear:=gear
		while gear<4 and truck.speed>=gear*shift: gear+=1
		while gear>1 and truck.speed<(gear-1)*shift-1.6*ratio: gear-=1
		if previous_gear!=gear: clutch=0.28
	clutch=move_toward(clutch,1.0,dt*(3.5+6.0*tune))
	var torque:=3.9*(1.0+0.46*intake+0.75*turbo+0.25*header)
	torque*=clutch*(1.0-0.68*wear)*(1.0-(gear-1)*0.11)
	var gear_speed:=gear*8.5*ratio
	var limit:=minf(29.5+7.0*intake+9.0*turbo+2.5*header,gear_speed)
	var grip := 0.68 if installed[1] else 0.14
	var brakes := 12.0 * (1.55 if installed[2] else 1.0)
	var before:=truck.speed
	var collision_speed := truck.drive(dt, throttle, turn, handbrake, torque if ignition else 0.0, grip, limit, brakes, moped,weather.wetness,service_brake,ignition)
	if video.counter: video.sprint(before,truck.speed,dt)
	if collision_speed > 2.0:
		if cab.active and stage==1: cab.tip=0
		var damage := minf(0.85,0.00095*pow(collision_speed-2.0,2))
		wear = minf(1,wear+damage)
		hud.toast("Удар %.0f км/ч • состояние %d%%" % [collision_speed*3.6,roundi((1-wear)*100)])
	if kind() == "glass":
		shake_glass(dt,collision_speed)
	var desired_rpm := 750.0 + absf(truck.speed) / gear_speed * (3650+1850*tune) + maxf(throttle, 0) * 360
	rpm = move_toward(rpm, desired_rpm if ignition else 0.0, dt * 3300)
	truck.sound(ignition, rpm, throttle)

func tick_engine(dt: float) -> void:
	if crank_left > 0:
		crank_left = maxf(0, crank_left - dt)
		if crank_left == 0:
			ignition = true
			guide.started=true
			rpm = 980
			hud.toast("Мотор завёлся")
			save_game()
	if ignition:
		fuel = maxf(0, fuel - dt * (0.008 + absf(truck.speed) * 0.00155) * (1.3 if installed[4] else 1.0) * (0.82 if installed[6] else 1.0))
		var low_coolant := maxf(0, 0.5 - shop.reservoirs[1] / 100.0)
		var target_heat := 74.0 - 9.0 * int(installed[8]) + absf(truck.speed) * (1.35 if not installed[3] else 0.58) + wear * 30 + low_coolant * 19
		if shop.reservoirs[0] < 50.0 and rpm > 3200:
			wear = minf(1, wear + dt * 0.0007)
		heat = move_toward(heat, target_heat, dt * 0.9)
		if heat > 107:
			wear = minf(1, wear + dt * 0.003)
		if fuel <= 0 or wear >= 0.97:
			ignition = false
			hud.toast("Двигатель заглох • " + ("нет топлива" if fuel <= 0 else "нужен ремонт"))
	else:
		heat = move_toward(heat, 20, dt * 0.6)
	if not driving:
		truck.brake_material.emission_enabled=false
		truck.sound(ignition, 750, 0)
	truck.instruments(rpm if ignition else 0.0, fuel, heat, gear)

func update_camera(dt := 1.0/60.0) -> void:
	var old_position:=camera.position
	if riding:
		camera.position = moped.frame.to_global(Vector3(0, 1.52, 0.12))
		camera.rotation = Vector3(pitch+moped.rotation.x+moped.frame.rotation.x*0.55, moped.rotation.y + yaw, moped.rotation.z + moped.frame.rotation.z * 0.55)
	elif driving:
		camera.position = truck.to_global(Vector3(-0.43, 1.58, 0.09))
		camera.rotation = Vector3(pitch+truck.rotation.x, truck.rotation.y + yaw, truck.rotation.z)
	else:
		camera.position = hunter.position + Vector3(0, (1.18 if down(KEY_CTRL) else 1.65) + lift, 0)
		camera.rotation = Vector3(pitch, yaw, 0)
	hands.transform=camera.transform
	follow.position_camera(self,dt)
	var perspective:=int(driving)+2*int(riding)+4*int(follow.enabled)
	if not driving and previous_view!=perspective: video.reset_sprint()
	if previous_view!=perspective or camera.position.distance_squared_to(old_position)>16:
		camera.reset_physics_interpolation()
		hands.reset_physics_interpolation()
		follow.reset_physics_interpolation()
		previous_view=perspective
	work.catch_game.present(self,dt)
	truck.mirrors.update(camera,dt)

func seat() -> void:
	if riding:
		dismount_moped()
		return
	if driving:
		if truck.ground_speed() > 0.9:
			hud.toast("Остановите пикап, чтобы выйти")
			return
		for candidate in [Vector3(-1.64, 0, 0), Vector3(1.64, 0, 0), Vector3(0, 0, 3.05)]:
			var exit_point := truck.to_global(candidate)
			exit_point.y = World.Hills.height(exit_point)
			if can_walk(exit_point):
				hunter.position = exit_point
				truck.speed=0
				truck.dynamics.reset()
				driving = false
				yaw = truck.rotation.y + PI / 2
				pitch = 0
				return
		hud.toast("Выход заблокирован")
	elif shop.held != -1:
		hud.toast("Освободите руки • Q")
	else:
		var truck_distance := hunter.position.distance_to(truck.position)
		var moped_distance := hunter.position.distance_to(moped.position)
		if moped_distance <= 2.1 and moped_distance < truck_distance:
			riding = true
			yaw = 0
			pitch = -0.10
			hud.toast("W • вперёд, S • тормоз и задний ход, Space • стоп, F • слезть")
			save_game()
		elif truck_distance <= 3.35:
			enter_truck()
		else:
			hud.toast("Подойдите к пикапу или мопеду")

func enter_truck() -> void:
	driving = true
	truck.door.rotation.y = 0
	yaw = 0
	pitch = -0.065
	hud.toast("I • зажигание   Shift • тормоз   Space • ручник   X • дворники   T • такси")

func dismount_moped() -> void:
	if absf(moped.speed) > 0.9:
		hud.toast("Остановите мопед, чтобы слезть")
		return
	for candidate in [Vector3(-0.88, 0, 0), Vector3(0.88, 0, 0), Vector3(0, 0, 1.38)]:
		var exit_point := moped.to_global(candidate)
		exit_point.y = World.Hills.height(exit_point)
		if can_walk(exit_point):
			hunter.position = exit_point
			riding = false
			moped.stop()
			yaw = moped.rotation.y
			pitch = 0
			save_game()
			return
	hud.toast("Выход заблокирован")

func start_engine() -> void:
	if riding:
		hud.toast("Мопед уже готов к поездке")
	elif not driving:
		hud.toast("F • сядьте в кабину")
	elif ignition or crank_left > 0:
		ignition = false
		crank_left = 0
		truck.motor.silence()
		hud.toast("Зажигание выключено")
	elif not shop.assembled() or fuel < 0.1 or wear >= 0.97:
		truck.motor.crank(false)
		var reason := "нужен ремонт"
		if not shop.assembled():
			reason = "проверьте " + shop.missing().to_lower()
		elif fuel < 0.1:
			reason = "в баке нет топлива"
		hud.toast("Стартер щёлкнул • " + reason)
	else:
		crank_left = truck.motor.CRANK_TIME
		truck.motor.crank(true)
		truck.hood.rotation.x = 0
		hud.toast("Стартер крутит двигатель…")

func horn() -> void:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var frames := PackedByteArray()
	frames.resize(11024)
	for i in 5512:
		var f := float(i) / float(sample.mix_rate)
		var gain := minf(i / 180.0, (5512 - i) / 480.0)
		var wave := sin(TAU * f * 218) * 0.55 + sin(TAU * f * 287) * 0.38
		frames.encode_s16(i * 2, int(wave * gain * 7600))
	sample.data = frames
	var player := AudioStreamPlayer.new()
	player.stream = sample
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func aim(at: Vector3, reach: float, spread: float) -> float:
	var offset := at - camera.position
	var length := at.distance_to(hands.position) if follow.enabled else offset.length()
	if length < 0.05 or length > reach:
		return -1
	var along := offset.dot(-camera.global_transform.basis.z)
	var miss := (offset + camera.global_transform.basis.z * along).length()
	if along < 0.1 or miss > spread:
		return -1
	return 1.0 - miss / spread - length * 0.022

func panel_in_reach() -> MeshInstance3D:
	if driving or riding or shop.held != -1 or ignition or crank_left > 0 or truck.position.distance_to(World.GARAGE) > 8:
		return null
	if hunter.position.distance_to(truck.position) > 5:
		return null
	var reach:=2.8+(camera.position.distance_to(hands.position) if follow.enabled else 0.0)
	var end := camera.position - camera.global_transform.basis.z * reach
	var ray := PhysicsRayQueryParameters3D.create(camera.position, end)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and (not follow.enabled or hands.position.distance_to(hit.position)<=2.8):
		var panel: Node = hit.collider.get_parent()
		if truck.paint_faces.has(panel) and Pickup.PANELS.has(str(panel.name)):
			for span: Vector2i in truck.paint_faces[panel]:
				if hit.face_index >= span.x and hit.face_index < span.y:
					return panel
	return null

func sand_body() -> void:
	var panel := panel_in_reach()
	if panel:
		if truck.rust.get(str(panel.name), 100) == 0:
			hud.toast("Панель уже очищена")
			return
		var remaining := truck.sand(panel)
		hud.toast("%s • осталось ржавчины %d%%" % [Pickup.PANELS[str(panel.name)], remaining])
		save_game()

func choose_target() -> void:
	sanding_panel = panel_in_reach()
	target = ""
	target_id = -1
	target_name = ""
	if driving or riding:
		return
	var score := -1.0
	for i in Workshop.PARTS.size():
		if shop.bench[i].visible and shop.held == -1:
			var candidate := aim(shop.bench[i].global_position, 2.75, 0.28)
			if candidate > score:
				score = candidate
				set_target("part", i, "Взять • " + Workshop.PARTS[i][0])
		if shop.bolts[i] >= 0 and shop.held == -2 and truck.hood.rotation.x > 0.4:
			var candidate := aim(shop.bolt_point(i), 3.05, 0.13)
			if candidate > score:
				score = candidate
				set_target("bolt", i, "%s • болты %d/%d" % [Workshop.PARTS[i][0], shop.bolts[i], Workshop.PARTS[i][2]])
	for i in 3:
		if shop.held == -1:
			var candidate := aim(shop.fluids[i].global_position, 2.7, 0.28)
			if candidate > score:
				score = candidate
				set_target("fluid", i, "Взять • %s %d%%" % [Workshop.FLUIDS[i], ceili(shop.canisters[i])])
	var wrench_point: Vector3 = shop.wrench.global_position
	if shop.held == -2:
		wrench_point = shop.item_homes[shop.wrench]
	var near_wrench := aim(wrench_point, 2.7, 0.28)
	if shop.held in [-1, -2] and near_wrench > score:
		score = near_wrench
		set_target("wrench", -1, "Вернуть ключ" if shop.held == -2 else "Взять гаечный ключ")
	if shop.held in [2,3] and not shop.paired and shop.bolts[2]<0 and shop.bolts[3]<0:
		var other := 5-shop.held
		if aim(shop.bench[other].global_position,2.75,0.25)>-1:
			set_target("pair",other,"Соединить поршни с шатунами")
	var hood_point := truck.to_global(Vector3(0, 1.3, -1.67))
	if shop.held >= 0 or shop.held <= -3:
		var socket := hood_point
		var tolerance := 0.91
		if shop.held >= 0:
			socket = truck.to_global(shop.socket())
			tolerance = 0.125
		if aim(socket, 3.05, tolerance) > -1:
			var caption := "Установить • " + str(Workshop.PARTS[shop.held][0]) if shop.held >= 0 else ""
			if shop.held <= -3:
				var id := -shop.held - 3
				caption = "%s • залить до 25 п. п. (%d%% в системе)" % [Workshop.FLUIDS[id], roundi(fluid_level(id))]
			set_target("mount", -1, caption)
	elif target.is_empty() and not ignition and crank_left == 0 and aim(hood_point, 2.9, 0.60) > -1:
		set_target("hood", -1, "Капот")
	if target.is_empty() and aim(truck.to_global(Vector3(-0.95, 1.10, -0.16)), 2.5, 0.37) > -1:
		set_target("door", -1, "Дверь водителя")
	if target.is_empty() and aim(truck.to_global(Vector3(0, 1.02, 2.34)), 2.7, 0.57) > -1:
		set_target("gate", -1, "Задний борт")
	if target.is_empty() and aim(moped.position + Vector3.UP * 0.70, 2.8, 0.48) > -1:
		set_target("moped", -1, "Сесть на мопед (F)")
	if target.is_empty():
		for i in residents.people.size():
			if aim(residents.people[i].position+Vector3.UP*1.3,2.8,0.38)>-1:
				set_target("talk",i,"Поговорить • "+residents.NAMES[i])
				break
	if target.is_empty(): work.choose(self)
	if target.is_empty() and hunter.position.distance_to(World.DEPOT) < 3.3:
		set_target("depot", -1, "Доска заказов")
	if target.is_empty() and hunter.position.distance_to(world.store.to_global(world.store.COUNTER))<1.8:
		set_target("checkout",-1,"Касса и сервис")
	if target.is_empty():
		for i in world.store.AISLES.size():
			if hunter.position.distance_to(world.store.to_global(world.store.AISLES[i]))<1.35:
				set_target("aisle",i,world.store.SECTIONS[i])
				break
	if target.is_empty() and hunter.position.distance_to(World.SHOP) < 3.5:
		set_target("shop", -1, "Запчасти и сервис")
	if target.is_empty() and hunter.position.distance_to(shop.bench_marker.slide(Vector3.UP)) < 2.05:
		set_target("upgrade", -1, "Установка тюнинга")
	if target.is_empty() and hunter.position.distance_to(World.Hills.WEST_SERVICE)<3.2:
		set_target("service",-1,"Сервис «Запад»")
	if target.is_empty() and hunter.position.distance_to(nearest_station()) < 3.2:
		set_target("station", -1, "Колонка АИ-92")
	if target.is_empty():
		for location in [["post",World.Sites.POST],["water",World.Sites.WATER]]:
			if hunter.position.distance_to(location[1]+World.Sites.DESK) < 1.65:
				set_target(location[0],-1,"Рейсы почты" if location[0]=="post" else "Наряды насосной")
		for fixture in [[World.Sites.PRESS,"stamp","Поставить почтовый штемпель"],[World.Sites.VALVE,"prime","Заполнить линию"],[World.Sites.SWITCH,"start","Включить насос"],[World.Sites.OUTLET,"sample","Проверить напор"]]:
			if hunter.position.distance_to(fixture[0]) < 1.35:
				set_target(fixture[1],-1,fixture[2])
	if job >= 0 and kind() != "rally" and hunter.position.distance_to(destination()) < interaction_radius():
		set_target("delivery", -1, current_step()[1])

	if relay.stage in [1,2,5] and relay.near(self):
		set_target("relay",-1,"Почтовая ячейка 047" if relay.stage==1 else "Пульт весовой")
	if target.is_empty() and story.near(self):
		set_target("story",-1,story.TASKS[story.chapter])

func interaction_radius() -> float:
	var step := current_step()
	if step.size() > 4:
		return 1.35
	return 2.1 if step[2] else 4.0

func set_target(kind: String, id: int, caption: String) -> void:
	target = kind
	target_id = id
	target_name = caption

func interact() -> void:
	if work.fishing(): return
	if riding:
		return
	if driving:
		if job >= 0 and truck.position.distance_to(destination()) < 8:
			deliver()
		return
	choose_target()
	match target:
		"bank","still","vendor","salvage","scrap": work.interact(self)
		"part": hud.toast(shop.take(target_id))
		"bolt":
			if not ignition and crank_left == 0:
				hud.toast(shop.tighten(target_id))
		"pair":
			shop.pair_kit()
			hud.toast("Поршневые пальцы установлены • вставьте сборки в четыре цилиндра")
			save_game()
		"mount": mount()
		"wrench":
			shop.held = -1 if shop.held == -2 else -2
			if shop.held == -1:
				shop.wrench.position = shop.item_homes[shop.wrench]
			shop.refresh()
			hud.toast("В руках • гаечный ключ" if shop.held == -2 else "Ключ на верстаке")
		"fluid":
			shop.take_fluid(target_id)
			hud.toast("В руках • %s %d%%" % [Workshop.FLUIDS[target_id], ceili(shop.canisters[target_id])])
		"moped": seat()
		"talk": hud.toast(residents.NAMES[target_id]+" • "+residents.LINES[target_id])
		"hood": truck.hood.rotation.x = 0 if truck.hood.rotation.x > 0.4 else 1.13
		"door": truck.door.rotation.y = 0 if truck.door.rotation.y != 0 else -1.05
		"gate": truck.tailgate.rotation.x = 0 if truck.tailgate.rotation.x != 0 else PI / 2
		"relay": menu("relay")
		"story": menu("story")
		"station": menu("station")
		"service": menu("service")
		"depot": menu("depot")
		"shop": menu("shop")
		"checkout": menu("checkout")
		"aisle": menu(["parts","fluids","supplies"][target_id])
		"upgrade": menu("upgrade")
		"post","water": menu(target)
		"stamp","start","prime","sample":
			if operate_fixture(target):
				save_game()
		"delivery": deliver()

func mount() -> void:
	if ignition or crank_left > 0 or truck.hood.rotation.x < 0.4:
		hud.toast("Заглушите мотор и откройте капот")
		return
	if shop.held >= 0:
		hud.toast(shop.install())
	elif shop.held <= -3:
		var id := -shop.held - 3
		if id != 2 and shop.fastened() != Workshop.PARTS.size():
			hud.toast("Затяните все детали перед заправкой")
			return
		var before := fluid_level(id)
		var amount := shop.transfer(id, before)
		if amount <= 0:
			hud.toast("Система заполнена" if before >= 100 else "Канистра пуста")
			return
		if id == 2:
			fuel = minf(24, fuel + amount * 0.24)
		else:
			shop.reservoirs[id] += amount
		hud.toast("%s • в системе %d%%, в канистре %d%%" % [Workshop.FLUIDS[id], roundi(fluid_level(id)), ceili(shop.canisters[id])])
	save_game()

func fluid_level(id: int) -> float:
	return fuel / 24.0 * 100.0 if id == 2 else shop.reservoirs[id]

func drop_item() -> void:
	if driving or riding or shop.held == -1:
		return
	var forward := -camera.global_transform.basis.z.slide(Vector3.UP).normalized()
	var at := hunter.position
	for offset in [0.85, 1.32, 0.38, 0.0]:
		var spot: Vector3 = hunter.position + forward * float(offset)
		spot.y = World.Hills.height(spot)
		if can_walk(spot) and shop.drop_spot_free(spot):
			at = spot
			break
	if shop.drop(at):
		hud.toast("Предмет оставлен на земле")
		save_game()

func secondary() -> void:
	if driving or riding:
		return
	choose_target()
	if target == "bolt" and not ignition and crank_left == 0:
		hud.toast(shop.remove(target_id))
		save_game()

func start_cab() -> bool:
	if cup.active or not driving or truck.ground_speed()>cab.STOP_SPEED or job>=0 or not shop.assembled(): return false
	job=JOBS.find_custom(func(entry): return entry.get("kind","")=="taxi")
	stage=0
	cab.active=true
	cab.count=0
	cab.earnings=0
	cab.tip=60
	update_contract()
	save_game()
	hud.hide_menu()
	hud.toast("На линии • "+str(current_step()[1]))
	return true

func can_have_privacy() -> bool:
	var local:=hunter.position-World.GARAGE
	return session and not driving and not riding and shop.held==-1 and life.active.is_empty() and absf(local.x)<5.9 and absf(local.z)<6.8

func start_private() -> void:
	if not can_have_privacy(): return
	private_time=2.5
	menu("privacy")
	hud.overlay.color=Color.BLACK

func finish_private(completed_action:bool) -> void:
	private_time=0
	hud.overlay.color=Color("#171d1ce9")
	hud.hide_menu()
	if completed_action:
		advance_clock(5.0/1440.0)
		save_game()
		hud.toast("Прошло пять минут")
	else:
		hud.toast("Действие отменено")

func current_step() -> Array:
	return cab.step(stage) if cab.active else JOBS[job].route[stage]

func kind() -> String:
	return JOBS[job].get("kind","") if job >= 0 else ""

func destination() -> Vector3:
	var point: Vector3 = current_step()[0]
	point.y = World.Hills.height(point)
	return point

func intact_panes() -> int:
	return ceili(glass_condition*props.PANES)

func reward_due() -> int:
	if cab.active: return cab.base_fare()+cab.tip
	var reward: int = wallet.agreed if wallet.agreed>0 else JOBS[job].reward
	return roundi(float(reward)*intact_panes()/props.PANES) if kind() == "glass" else reward

func shake_glass(dt: float, impact_speed: float) -> void:
	var before := intact_panes()
	var shock := maxf(0,truck.bump_acceleration-5.0)
	glass_condition = maxf(0,glass_condition-minf(shock,45)*dt*0.013-impact_speed*0.026)
	if before == intact_panes():
		return
	if intact_panes() == 0:
		end_contract()
		hud.toast("Стекло разбито. Заказ закрыт без оплаты.")
	else:
		props.show_glass(true,intact_panes())
		truck.payload = 0.24*intact_panes()/props.PANES
		hud.toast("Треснуло стекло • цело %d из %d" % [intact_panes(),props.PANES])
		save_game()

func update_contract() -> void:
	props.show_glass(kind()=="glass",intact_panes())
	truck.payload = 0.24*intact_panes()/props.PANES if kind()=="glass" else (0.32 if job>=0 and current_step()[3] else 0.0)
	props.taxi_sign.visible=cab.active
	if kind()=="taxi" and stage==1: truck.payload=0.055
	beacon.visible = job >= 0
	truck.cargo.visible = job >= 0 and current_step()[3]
	papers.visible = job >= 0 and current_step()[2] and current_step().size() == 4 and kind() != "rescue"
	if job >= 0:
		beacon.position = destination()
		var fixture: bool = current_step().size() > 4
		beacon.get_child(0).scale = Vector3(0.25,1.0,0.25) if fixture else Vector3.ONE
		beacon.get_child(1).position.y = 1.98 if fixture else 2.45
	props.refresh(kind(),stage,beacon)
	world.traffic.stranded.visible = kind() == "rescue" or world.traffic.recently_repaired

func can_accept(index: int, office := "depot") -> bool:
	if cup.active or job >= 0 or index < 0 or index >= JOBS.size():
		return false
	var entry: Dictionary = JOBS[index]
	var on_foot: bool = entry.get("foot",false)
	if office == "depot":
		return hunter.position.distance_to(World.DEPOT)<3.3 if on_foot else truck.position.distance_to(World.DEPOT)<=13 and shop.assembled()
	if entry.get("office","") != office or driving or riding:
		return false
	var origin: Vector3 = World.Sites.POST if office == "post" else World.Sites.WATER
	return hunter.position.distance_to(origin+World.Sites.DESK)<1.65 and (on_foot or (truck.position.distance_to(origin)<15 and shop.assembled()))

func accept(index: int, office := "depot") -> bool:
	if not can_accept(index,office):
		return false
	job = index
	wallet.agreed=wallet.quote(index)
	glass_condition = 1.0
	if kind() == "rescue":
		world.traffic.recently_repaired = false
	last_gate_position = truck.position
	repair_time = 0
	stage = 0
	job_seconds = JOBS[job].get("seconds", 0)
	update_contract()
	save_game()
	return true

func end_contract() -> void:
	wallet.agreed=0
	cab.active=false
	job = -1
	stage = 0
	job_seconds = 0
	update_contract()
	save_game()

func tick_contract(dt: float) -> void:
	if job >= 0 and JOBS[job].has("seconds"):
		job_seconds = maxf(0, job_seconds - dt)
		if job_seconds <= 0:
			end_contract()
			hud.toast("Срок доставки истёк. Новый заказ можно взять на складе.")
			return
	if kind() == "rally":
		# Cross the plane between the two posts in route order and in the direction of travel.
		var axis := Vector3.FORWARD if stage < 2 else Vector3.RIGHT
		var goal := destination()
		var before := (last_gate_position-goal).dot(axis)
		var after := (truck.position-goal).dot(axis)
		if driving and before < 0 and after >= 0 and truck.position.distance_to(last_gate_position) < 8:
			var crossing := last_gate_position.lerp(truck.position,-before/(after-before))
			if crossing.distance_to(goal) <= 3.6:
				advance_stage()
		last_gate_position = truck.position
	if kind() == "rescue" and stage == 1:
		work_on_engine(dt,down(KEY_E))

func deliver() -> bool:
	if job < 0:
		return false
	var step := current_step()
	if kind() == "rally" or (kind() == "rescue" and stage == 1):
		return false
	if kind() == "taxi" and not driving:
		hud.toast("Сядьте за руль и остановите пикап у пассажирской метки")
		return false
	if step[2]:
		if driving or riding or hunter.position.distance_to(destination()) >= interaction_radius():
			hud.toast("Выйдите из транспорта и подойдите к документам")
			return false
	elif truck.position.distance_to(destination()) > (4.0 if cab.active else 8.0) or truck.ground_speed() > (cab.STOP_SPEED if cab.active else 1.0):
		hud.toast("Остановите пикап у метки")
		return false
	if step.size()>4 and not operate_fixture(step[4]):
		return false
	advance_stage()
	return true

func operate_fixture(action: String) -> bool:
	if action == "sample":
		if world.sites.state.records["water.pump"].value != 2:
			hud.toast("Напора нет. Заполните линию вентилем и включите насос на щите.")
			return false
		world.sites.outlet_flow.restart()
		world.sites.outlet_flow.emitting = true
		hud.toast("Вода идёт • давление 3,2 бар")
		return true
	var id := "post.press" if action=="stamp" else "water.pump"
	if not world.sites.command(id,action):
		hud.toast("Сначала откройте впускной вентиль и заполните линию")
		return false
	hud.toast({"stamp":"Поставлен почтовый штемпель","prime":"Линия заполнена","start":"Насос работает • 3,2 бар"}[action])
	return true

func work_on_engine(dt: float, pressing: bool) -> void:
	if driving or riding or shop.held != -1 or hunter.position.distance_to(destination()) >= 2.1 or not pressing:
		repair_time = 0
		return
	repair_time += dt
	if repair_time >= 3:
		repair_time = 0
		advance_stage()

func advance_stage() -> void:
	if stage + 1 < JOBS[job].route.size():
		stage += 1
		update_contract()
		hud.toast(current_step()[1])
		save_game()
	else:
		var reward := reward_due()
		wallet.record(reward,"Такси • "+str(cab.stop_for(1)[0]) if cab.active else JOBS[job].name,clock)
		if not cab.active: wallet.finish(job)
		completed += 1
		if cab.active:
			cab.count+=1
			cab.earnings+=reward
			cab.sequence=(cab.sequence+1)%cab.TRIPS.size()
			cab.tip=60
			stage=0
			update_contract()
			save_game()
			hud.toast("Поездка оплачена • +$%d. Следующая подача • %s" % [reward,cab.stop_for(0)[0]])
			return
		if kind() == "rescue":
			world.traffic.recently_repaired = true
			world.traffic.rescue_motor.crank(true)
		if kind() == "taxi":
			props.leave(truck.to_global(Vector3(1.7,0,0)))
		end_contract()
		hud.toast("Заказ выполнен • +$%d" % reward)

func nearest_station() -> Vector3:
	return World.Hills.EAST_GAS if hunter.position.distance_to(World.Hills.EAST_GAS)<hunter.position.distance_to(World.GAS) else World.GAS

func at_service() -> bool:
	var west:=hunter.position.distance_to(World.Hills.WEST_SERVICE)<3.2
	if not west and hunter.position.distance_to(World.SHOP)>14.0: return false
	return truck.position.distance_to(World.Hills.WEST_SERVICE if west else World.SHOP)<13

func can_refuel() -> bool:
	return not driving and not riding and not ignition and crank_left == 0 and absf(truck.speed) < 0.1 and hunter.position.distance_to(nearest_station()) < 3.2 and truck.position.distance_to(nearest_station()) <= 7.0

func fuel_amount(litres: float) -> float:
	return clampf(litres, 0, 24.0 - fuel)

func refuel(litres: float) -> bool:
	var amount := fuel_amount(litres)
	var cost := ceili(amount * World.GAS_PRICE)
	if not can_refuel() or cost == 0 or money < cost:
		return false
	fuel += amount
	wallet.record(-cost,"АИ-92 • %.2f л"%amount,clock)
	save_game()
	return true

func purchase(id: int) -> bool:
	var price: int = Workshop.UPGRADES[id][1]
	if owned[id] or money < price:
		return false
	wallet.record(-price,Workshop.UPGRADES[id][0],clock)
	owned[id] = true
	save_game()
	return true

func fit(id: int) -> bool:
	if not owned[id] or installed[id] or truck.position.distance_to(World.GARAGE) > 8 or ignition or crank_left > 0:
		return false
	installed[id] = true
	shop.tuning.apply(installed)
	truck.suspension.heavy_duty = installed[9]
	if id == 5:
		truck.paint(Color("#4b6955"))
	save_game()
	return true

func update_hud() -> void:
	var position_on_map := truck.position if driving else (moped.position if riding else hunter.position)
	var area := "КОЛЬЦЕВАЯ ДОРОГА" if absf(World.Hills.radius(position_on_map)-World.Hills.RING)<10 else "ОКРУГ СОСНОВЫЙ КРАЙ"
	for landmark in [[World.Hills.EAST_GAS,"АЗС «ВОСТОК»"],[World.Hills.WEST_SERVICE,"СЕРВИС «ЗАПАД»"],[World.GARAGE, "РАЙОННЫЙ ГАРАЖ"], [World.DEPOT, "СКЛАД ПЕРЕВОЗОК"], [World.SHOP, "МАГАЗИН И СЕРВИС"], [World.GAS, "АЗС «СЕВЕР»"], [World.Sites.POST,"СЕЛЬСКАЯ ПОЧТА"], [World.Sites.WATER,"НАСОСНАЯ № 2"]]:
		if position_on_map.distance_to(landmark[0]) < 22:
			area = landmark[1]
	if World.Hills.ridge_height(position_on_map) > 0.1:
		area = "СОСНОВЫЙ ГРЕБЕНЬ"
	var surface := "снежная целина"
	if World.Hills.asphalt(position_on_map):
		surface="заснеженная обочина" if World.Hills.lane_offset(position_on_map)>4.4 else "расчищенная дорога"
	elif World.Hills.dirt_lane(position_on_map):
		surface="укатанный снег"
	elif World.Hills.concrete_pad(position_on_map):
		surface="бетон"
	hud.location.text = area+"   /   "+weather.NAMES[weather.target]
	hud.details.text = "$%d  /  %s" % [money, "%d км/ч   •   %s" % [int(truck.ground_speed() * 3.6), surface] if driving else "Пешком"]
	if cab.active and driving:
		hud.details.text+="   /   Такси • $%d + $%d чаевых" % [cab.base_fare(),cab.tip]
	if riding:
		hud.details.text = "$%d  /  Мопед • %s%d км/ч" % [money, "Задний ход • " if moped.speed < -0.05 else "", roundi(absf(moped.speed) * 3.6)]
		hud.objective.text = "S • тормоз / назад   /   Space • стоп   /   F • слезть"
	elif driving:
		var status := "Двигатель работает" if ignition else ("Запуск…" if crank_left > 0 else "I • зажигание")
		hud.objective.text = "%s   Бензин %d%%   %d °C   Износ %d%%" % [status, roundi(fluid_level(2)), int(heat), int(100 * wear)]
	else:
		var hand := "Свободные руки"
		if shop.held == -2:
			hand = "Гаечный ключ"
		elif shop.held <= -3:
			hand = "%s %d%%" % [Workshop.FLUIDS[-3 - shop.held], ceili(shop.canisters[-3 - shop.held])]
		elif shop.held >= 0:
			hand = Workshop.PARTS[shop.held][0]
		hud.objective.text = "%s   /   Детали %d/%d" % [hand, shop.fastened(), Workshop.PARTS.size()]
	hud.prompt.text = "E   " + target_name if not target.is_empty() else ""
	if is_instance_valid(sanding_panel):
		var panel_id := str(sanding_panel.name)
		hud.prompt.text += "   K   %s • ржавчина %d%%" % [Pickup.PANELS[panel_id], truck.rust.get(panel_id,100)]
	if target == "moped":
		hud.prompt.text = "F   Сесть на мопед"
	if driving and job<0:
		hud.prompt.text="T   Рация такси     P   Кубок"
	if driving and job >= 0 and truck.position.distance_to(destination()) < (4.0 if cab.active else 8.0):
		hud.prompt.text = ("F   Выйти к метке" if current_step()[2] else "E   " + str(current_step()[1])) if truck.ground_speed() <= (cab.STOP_SPEED if cab.active else 1.0) else "Shift   Остановиться у метки"
	if kind() == "rally" and driving and truck.position.distance_to(destination()) < 50:
		hud.prompt.text = "Пройдите между флагами по ходу маршрута"
	if kind() == "rescue" and stage == 1 and not driving and not riding and hunter.position.distance_to(destination()) < 2.1:
		hud.prompt.text = "Удерживайте E   •   запуск %d%%" % int(repair_time/3*100) if shop.held == -1 else "Q   Освободить руки"
	work.display(self)
	if relay.equipped:
		hud.objective.text="Импульсник   /   ЛКМ • огонь   /   1 • убрать"
	if relay.stage==3:
		hud.navigation.text="Весовая • отключено %d/4   /   Щит %d/4"%[relay.hits.count(2),relay.shield]
		hud.crosshair.visible=true
		return
	hud.crosshair.visible = not driving and not riding
	hud.navigation.text = ""
	var goal: Vector3
	var caption: String
	var work_marker:=waypoint_name in work.TITLES.values() or waypoint_name.begins_with("Лом")
	if waypoint.is_finite() and position_on_map.distance_to(waypoint)<(1.8 if work_marker else 6.0):
		hud.toast("Вы на месте • "+waypoint_name)
		waypoint=Vector3.INF
		waypoint_name=""
		save_game()
	if cup.active:
		goal=cup.gate(cup.sector)
		hud.prompt.text=""
		caption="Старт" if cup.sector==0 else ("Финиш" if cup.sector==cup.SECTORS else "Ворота %02d"%cup.sector)
		if position_on_map.distance_to(goal)<85 and (position_on_map-goal).dot(goal.cross(Vector3.UP))>0:
			caption="Вернитесь за линию"
	elif waypoint.is_finite():
		goal=waypoint
		caption=waypoint_name
	elif work.fishing():
		return
	elif job >= 0:
		goal = destination()
		caption = current_step()[1]
		if kind() == "glass":
			caption += " • цело %d/%d • $%d" % [intact_panes(),props.PANES,reward_due()]
		if JOBS[job].has("seconds"):
			caption += " • %d с" % ceili(job_seconds)
	elif relay.stage in [1,2,4]:
		goal=relay.point()
		caption=relay.GOALS[relay.stage]
	elif story.chapter>0 and not story.ending:
		goal=story.point()
		caption=story.TASKS[story.chapter]
	elif shop.assembled():
		goal = World.DEPOT
		caption = "Склад перевозок"
	else:
		if not guide.hints or position_on_map.distance_to(World.GARAGE)>=15:
			hud.navigation.text = "Сборка двигателя   /   G • справочник"
		return
	var angle := wrapf(atan2(- (goal.x - position_on_map.x), - (goal.z - position_on_map.z)) - camera.rotation.y, -PI, PI)
	var arrow := "↑" if absf(angle) < 0.26 else ("←" if angle > 0 else "→")
	hud.navigation.text = "%s   %s   %d м" % [arrow, caption, position_on_map.distance_to(goal)]

func menu(which: String) -> void:
	var captions := {"cup":cup.TITLE,"video":"Графика и FPS","wallet":"Кошелёк и подработки","ledger":"История операций","still":"Самогонный аппарат","vendor":"Лавка на ферме","salvage":"Приёмный двор","bank":"Озёрный причал","privacy":"Личное время","cab":"Районное такси","relay":relay.TITLE,"guide":"Сборка двигателя", "story": story.TITLE, "main": "Rusty Pickup Simulator", "pause": "Пауза", "confirm": "Начать заново?", "post":"Сельская почта", "water":"Насосная № 2", "depot": "Доска заказов", "shop": "Автозапчасти", "parts":"Комплекты тюнинга", "fluids":"Масла и жидкости", "supplies":"Дорожные товары", "checkout":"Касса", "service":"Сервис", "upgrade": "Верстак тюнинга", "map": "Карта округа", "journal": "Журнал", "inventory": "Инвентарь", "settings": "Настройки", "station": "АЗС «Север»"}
	if which=="station" and nearest_station()==World.Hills.EAST_GAS: captions["station"]="АЗС «Восток»"
	hud.open(which, captions[which])
	weather.patter.stop()
	weather.update_in=0.0
	truck.motor.silence()
	moped.motor.silence()
	life.stream.hide()
	life.splash.emitting = false
	if crank_left > 0:
		crank_left = 0
	match which:
		"privacy":
			hud.paragraph("Дверь закрыта. Esc — прервать.")
		"cab":
			if cab.active:
				hud.paragraph("%s → %s   •   Тариф $%d   •   Чаевые $%d" % [cab.stop_for(0)[0],cab.stop_for(1)[0],cab.base_fare(),cab.tip])
				hud.paragraph("За смену поездок: %d. Заработано: $%d." % [cab.count,cab.earnings])
				hud.button("Сойти с линии",func(): end_contract(); hud.hide_menu(); hud.toast("Смена закрыта • заработано $%d" % cab.earnings))
			else:
				hud.paragraph("На остановке нажмите E для посадки и высадки. Диспетчер передаст следующий вызов сразу после оплаты. За поездку без столкновений пассажир оставит $60 чаевых.")
				if job>=0: hud.paragraph("Сначала завершите текущий заказ.")
				elif not shop.assembled(): hud.paragraph("Для работы соберите двигатель и долейте рабочие жидкости.")
				hud.button("Выйти на линию",start_cab,job>=0 or not shop.assembled())
			hud.button("Закрыть рацию",hud.hide_menu)
		"wallet","ledger","bank","still","vendor","salvage": work.page(self,which)
		"relay": relay.page(self)
		"guide": guide.page(self)
		"story": story.page(self)
		"main":
			hud.paragraph("Соберите мотор в гараже, оживите старый пикап и заработайте на его модернизацию.")
			if FileAccess.file_exists(save_path):
				hud.button("Продолжить", func(): if load_game(): begin())
			hud.button("Новая игра", func(): menu("confirm") if FileAccess.file_exists(save_path) else new_game())
			hud.button("Настройки", func(): menu("settings"))
			hud.button("Выход", func(): get_tree().quit())
		"confirm":
			hud.paragraph("Новое прохождение заменит текущее сохранение.")
			hud.button("Начать новую игру", new_game)
			hud.button("Вернуться", func(): menu("main"))
		"pause":
			hud.button("Продолжить", hud.hide_menu)
			hud.button("N • Кошелёк и подработки",func(): menu("wallet"))
			hud.button("P • "+cup.TITLE,func(): menu("cup"))
			hud.button("Рюкзак • предметы и действия", func(): menu("inventory"))
			hud.button("Настройки", func(): menu("settings"))
			hud.button("Эвакуироваться в гараж • бесплатно", recover)
			hud.button("Сохранить и выйти в главное меню", func(): save_game(); menu("main"))
			hud.button("Сохранить и закрыть игру", func(): save_game(); get_tree().quit())
		"cup": cup.page(self)
		"video": video.page(self)
		"settings":
			hud.button("Графика и FPS", func(): menu("video"))
			hud.button("Открыть папку Music", func(): OS.shell_open(radio.folder))
			hud.button("Обновить список музыки • треков %d" % radio.tracks.size(), func(): radio.rescan(); menu("settings"))
			hud.button("Коробка передач • " + ("механическая (Z / R)" if manual else "автоматическая"), func(): manual = not manual; menu("settings"))
			var channel := AudioServer.get_bus_index("Master")
			hud.button("Звук • " + ("выключен" if AudioServer.is_bus_mute(channel) else "включён"), func(): AudioServer.set_bus_mute(channel, not AudioServer.is_bus_mute(channel)); menu("settings"))
			hud.paragraph("F3 — частота кадров · WASD — движение · Мышь — обзор · V — сменить вид · Alt + мышь — осмотреть героя пешком · Shift — бег · Ctrl — присесть · Space — прыжок или ручник · Shift за рулём — тормоз · X — дворники\nE / ЛКМ — действие · Q — положить предмет на землю · ПКМ — ослабить крепление · F — кабина · I — зажигание\nK — зачистить панель в гараже · L — фары · H — сигнал · Z / R — передачи · P — кубок · G — гайд по сборке · N — заработок · J — журнал · Tab — инвентарь · M — карта")
			hud.button("Назад", func(): menu("pause" if session else "main"))
		"depot","post","water":
			if which=="depot" and relay.stage in [0,4]:
				hud.button("Диспетчер • "+relay.TITLE,func(): menu("relay"))
			hud.paragraph("Для грузовых рейсов нужен пикап. Пешие наряды можно выполнять на мопеде. Цена фиксируется при приёме. Повтор снижает оплату до 80%, затем до 60% на остаток дня.")
			for i in JOBS.size():
				var entry: Dictionary = JOBS[i]
				if which != "depot" and entry.get("office","") != which:
					continue
				var caption := "%s   •   $%d" % [entry.name,wallet.quote(i)]
				if wallet.multiplier(i)==125: caption+="   ★ Заказ дня +25%"
				elif wallet.multiplier(i)<100: caption+="   •   повтор −%d%%"%(100-wallet.multiplier(i))
				if entry.has("seconds"):
					caption += "   •   %d с" % entry.seconds
				hud.button(caption, func(): if accept(i,which): hud.hide_menu(); hud.toast(current_step()[1]), not can_accept(i,which))

		"station":
			hud.paragraph("АИ-92   •   $%d/л     |     Бак %.2f / 24 л     |     Баланс $%d" % [World.GAS_PRICE, fuel, money])
			if not can_refuel():
				hud.paragraph("Припаркуйте пикап в пределах 7 м от колонки, заглушите мотор и подойдите пешком.")
			for litres in [1.0, 5.0, 24.0]:
				var amount := fuel_amount(litres)
				var cost := ceili(amount * World.GAS_PRICE)
				var label := "До полного" if litres == 24.0 else "%d л" % int(litres)
				hud.button("%s   •   %.2f л за $%d" % [label, amount, cost], func(): if refuel(litres): menu("station"), not can_refuel() or cost == 0 or money < cost)
		"shop","parts","fluids","supplies","checkout":
			store_page(which)
		"service":
			hud.paragraph("Баланс $%d • Состояние пикапа %d%%" % [money,roundi((1-wear)*100)])
			var near := at_service()
			hud.button("Бензин • до 24 л за $%d"%service_price(false), func(): service(false), not near or ignition or crank_left>0 or money < service_price(false) or fuel >= 23.9)
			hud.button("Ремонт • $%d"%service_price(true), func(): service(true), not near or money < service_price(true) or wear < 0.01)
			hud.button("Пополнить гаражные канистры • $%d"%canister_price(), refill_canisters, money < canister_price() or shop.canisters.min() >= 100)
		"upgrade":
			hud.paragraph("Заглушите мотор и оставьте пикап рядом с гаражом. Чтобы убрать ржавчину, освободите руки, наведитесь на окрашенную панель и нажимайте K.")
			var clean := Pickup.PANELS.keys().all(func(id): return truck.rust.get(id,100) == 0)
			hud.button("Кузов очищен" if clean else "Пескоструйная очистка всего кузова • $150", restore_body, clean or ignition or crank_left > 0 or money < 150 or truck.position.distance_to(World.GARAGE) > 8)
			for i in Workshop.UPGRADES.size():
				if owned[i]:
					hud.button(Workshop.UPGRADES[i][0] + (" • установлено" if installed[i] else " • установить"), func(): if fit(i): menu("upgrade"), installed[i] or ignition or truck.position.distance_to(World.GARAGE) > 8)
			if not owned.has(true):
				hud.paragraph("Купленные запчасти появятся здесь.")
		"journal":
			hud.button("N • Кошелёк и подработки",func(): menu("wallet"))
			hud.button("P • "+cup.TITLE,func(): menu("cup"))
			hud.button("G • Пошаговая сборка двигателя",func(): menu("guide"))
			hud.paragraph(relay.journal())
			hud.paragraph(story.journal())
			hud.paragraph("Заказов выполнено: %d" % completed)
			if job >= 0:
				var entry: Dictionary = JOBS[job]
				hud.paragraph("%s   •   $%d" % ["Районное такси" if cab.active else entry.name, reward_due()])
				for i in entry.route.size():
					hud.paragraph("%s %s" % ["✓" if i < stage else ("→" if i == stage else "·"), cab.step(i)[1] if cab.active else entry.route[i][1]])
				if kind() == "rally":
					hud.paragraph("Проезжайте створы по порядку. На шоссе держитесь правой полосы, затем сверните на грунтовку к озеру.")
				elif kind() == "glass":
					hud.paragraph("Листов в стойке: %d из %d. За каждый целый лист начисляется 1/8 суммы заказа. Сбрасывайте скорость перед кочками. На причале остановитесь у метки и нажмите E." % [intact_panes(),props.PANES])
				elif kind() == "rescue" and stage == 1:
					hud.paragraph("С пусковым комплектом подойдите к передку универсала. Освободите руки и удерживайте E три секунды.")
				else:
					hud.paragraph("Подойдите пешком и нажмите E." if current_step()[2] else "Остановите пикап у метки и нажмите E.")
				if entry.has("seconds"):
					hud.paragraph("До конца рейса: %d с" % ceili(job_seconds))
				hud.button("Отказаться от заказа", func(): end_contract(); menu("journal"))
			elif shop.assembled():
				hud.paragraph("Новых заказов нет. Заедьте на склад перевозок и подойдите к доске.")

		"inventory":
			hud.button("Мастурбация • уединиться в гараже",start_private,not can_have_privacy())
			hud.paragraph("Мочевой пузырь %d%%   •   Удерживайте U пешком" % int(life.bladder))
			var available := shop.held == -1 and not driving and not riding and life.active.is_empty()
			hud.button("Выпить пиво • бутылок %d" % life.beers, func(): use_supply("beer"), life.beers == 0 or not available)
			hud.button("Выкурить сигарету • осталось %d" % life.cigarettes, func(): use_supply("smoke"), life.cigarettes == 0 or shop.held != -1 or not life.active.is_empty())
			for i in 3:
				hud.paragraph("%s   В пикапе %d%%   /   В канистре %d%%" % [Workshop.FLUIDS[i], roundi(fluid_level(i)), ceili(shop.canisters[i])])
			var lines := PackedStringArray()
			for i in Workshop.PARTS.size():
				var requires := PackedStringArray()
				for id in Workshop.PARTS[i][1]:
					requires.append(Workshop.PARTS[id][0])
				var requirement := "   ←   " + ", ".join(requires) if not requires.is_empty() and shop.bolts[i] < 0 else ""
				lines.append("%02d   %s   %s%s" % [i + 1, Workshop.PARTS[i][0], "на верстаке" if shop.bolts[i] < 0 else "%d/%d" % [shop.bolts[i], Workshop.PARTS[i][2]], requirement])
			hud.paragraph("\n".join(lines))
		"map":
			var county:=preload("res://county_map.gd").new()
			county.build(self)
	if which not in ["main", "pause", "confirm", "settings", "video"]:
		hud.button("Закрыть   Esc", hud.hide_menu)

func store_page(which: String) -> void:
	var store := world.store
	var departments := ["parts","fluids","supplies"]
	var navigation := hud.action_row()
	for i in departments.size():
		var tab: String = departments[i]
		hud.button(store.SECTIONS[i],func(): menu(tab),which==tab,navigation)
	hud.button("Корзина  $%d" % store.total(),func(): menu("checkout"),which=="checkout",navigation)
	hud.button("Сервис",func(): menu("service"),false,navigation)
	hud.paragraph("Баланс $%d" % money)
	if which=="shop":
		hud.paragraph("Выберите товары у стеллажей или в каталоге. Для оплаты подойдите к кассе в глубине зала.")
		return
	if which=="checkout":
		if not store.receipt.is_empty():
			hud.paragraph(store.receipt)
		if store.basket.is_empty():
			hud.paragraph("Корзина пуста")
			return
		for id: int in store.basket:
			var item := store.product(id)
			var row := hud.action_row()
			hud.button("−",func(): store.adjust(self,id,-1); menu(which),false,row)
			hud.button("+",func(): store.adjust(self,id,1); menu(which),store.basket[id]>=store.capacity(self,id),row)
			row.add_child(hud.label("%s   ×%d   •   $%d" % [item[0],store.basket[id],item[1]*store.basket[id]],18))
		var at_counter := hunter.position.distance_to(store.to_global(store.COUNTER))<1.8
		if not at_counter:
			hud.paragraph("Закройте каталог и подойдите к кассе с покупками.")
		hud.button("Оплатить $%d" % store.total(),func(): store.checkout(self); menu(which),not at_counter or store.total()>money)
		return
	var ids: Array = range(Workshop.UPGRADES.size()) if which=="parts" else ([store.OIL,store.COOLANT,store.PETROL] if which=="fluids" else [store.BEER,store.SMOKES])
	for id: int in ids:
		var item := store.product(id)
		var count := int(store.basket.get(id,0))
		var capacity := store.capacity(self,id)
		var info := "   •   в корзине %d" % count if count>0 else ""
		if capacity==0:
			info = "   •   уже куплено" if which=="parts" else "   •   канистра полна"
		hud.button("%s   $%d   •   %s%s" % [item[0],item[1],item[2],info],func(): store.adjust(self,id,1); menu(which),count>=capacity)

func buy_supply(beer: bool) -> void:
	var price := 5 if beer else 12
	if money < price:
		return
	wallet.record(-price,"Пиво" if beer else "Сигареты",clock)
	if beer:
		life.beers += 1
	else:
		life.cigarettes += 10
	save_game()
	menu("shop")

func use_supply(kind: String) -> void:
	if shop.held != -1 or (kind == "beer" and (driving or riding)):
		hud.toast("Выйдите из транспорта и освободите руки (Q)")
	elif life.consume(kind):
		hud.hide_menu()
		save_game()

	else:
		hud.toast("Дождитесь окончания действия" if not life.active.is_empty() else "Предмет закончился")

func service_price(repair: bool) -> int:
	if repair: return 18+roundi(190*clampf(wear,0,1)) if wear>=0.01 else 0
	return 8+ceili(fuel_amount(24)*World.GAS_PRICE) if fuel<23.9 else 0

func canister_price() -> int:
	var total:=0.0
	for i in 3:
		total+=(100.0-shop.canisters[i])*world.store.GOODS[world.store.OIL+i][1]/25.0
	return ceili(total)

func service(repair: bool) -> void:
	if not at_service():
		return
	if not repair and (ignition or crank_left>0): return
	if not wallet.record(-service_price(repair),"Ремонт пикапа" if repair else "Заправка в сервисе",clock): return
	if repair:
		wear = 0
		heat = minf(heat, 74)
	else:
		fuel = 24
	save_game()
	menu("service" if hunter.position.distance_to(World.Hills.WEST_SERVICE)<3.2 else "shop")

func refill_canisters() -> void:
	if not wallet.record(-canister_price(),"Пополнение канистр",clock): return
	shop.canisters.fill(100.0)
	shop.refresh()
	save_game()
	menu("service" if hunter.position.distance_to(World.Hills.WEST_SERVICE)<3.2 else "shop")

func restore_body() -> void:
	if ignition or crank_left > 0 or truck.position.distance_to(World.GARAGE) > 8 or money < 150:
		return
	if Pickup.PANELS.keys().all(func(id): return truck.rust.get(id,100) == 0):
		return
	for id in Pickup.PANELS:
		truck.rust[id] = 0
	wallet.record(-150,"Пескоструйная очистка",clock)
	truck.paint(Color("#4b6955") if installed[5] else Pickup.PAINT)
	save_game()
	menu("upgrade")

func recover() -> void:
	cup.cancel()
	work.stop_fishing(self,"")
	tracks.reset()
	driving = false
	riding = false
	moped.stop()
	shop.return_items()
	ignition = false
	crank_left = 0
	truck.speed = 0
	truck.position = World.GARAGE
	truck.rotation = Vector3(0,PI/2,0)
	truck.reset_suspension()
	if moped.hits_pickup(moped.position, truck):
		moped.reset()
	truck.hood.rotation.x = 0 if shop.assembled() else 1.13
	hunter.position = START
	yaw = PI
	pitch = -0.12
	lift = 0
	jump_speed = 0
	fuel = maxf(fuel, 2.0) if shop.assembled() else fuel
	if wear >= 0.97:
		wear = 0.82
	truck.motor.silence()
	hud.hide_menu()
	update_camera()
	reset_physics_interpolation()
	hud.toast("Пикап возвращён в гараж")
	save_game()

func begin() -> void:
	video.reset_sprint()
	session = true
	hud.hide_menu()
	update_camera()
	world.update_daylight(clock,weather.air.x,weather.air.z)
	weather.render_weather(self)
	update_hud()
	reset_physics_interpolation()

func new_game() -> void:
	cup.restore([])
	waypoint=Vector3.INF
	waypoint_name=""
	cab.restore({})
	follow.enabled=false
	guide.started=false
	guide.hints=true
	guide.refresh_in=0
	truck.screen.restore({})
	story.restore({})
	relay.restore({})
	weather.restore({})
	world.store.basket.clear()
	world.store.receipt=""
	world.sites.restore({})
	life.clear_action()
	life.cigarettes = 0
	life.beers = 0
	life.bladder = 28
	wallet.restore({},Wallet.START)
	work.restore(self,{})
	fuel = 0
	wear = 0
	heat = 20
	job = -1
	stage = 0
	job_seconds = 0
	truck.rust.clear()
	completed = 0
	rpm = 750
	gear = 1
	clutch = 1.0
	clock = 0.19
	owned.fill(false)
	installed.fill(false)
	shop.tuning.apply(installed)
	truck.suspension.heavy_duty = installed[9]
	props.goodbye = 0
	world.traffic.recently_repaired = false
	update_contract()
	shop.paired = false
	shop.inserted = 0
	shop.bolts.fill(-1)
	shop.reservoirs.fill(0.0)
	shop.canisters.fill(100.0)
	shop.return_items()
	moped.reset()
	truck.paint(Pickup.PAINT)
	truck.cargo.hide()
	truck.door.rotation.y = 0
	truck.tailgate.rotation.x = 0
	for lamp in truck.headlights:
		lamp.hide()
	beacon.hide()
	shop.refresh()
	begin()
	recover()
	world.traffic.restore([],[],truck,moped,hunter.position)
	save_game()
	hud.toast("G • сборка мотора    /    N • заработок и цены    /    У ворот ждёт мопед")

func pack(at: Vector3) -> Array:
	return [at.x, at.y, at.z]

func unpack(data: Array, fallback: Vector3) -> Vector3:
	if data.size() != 3:
		return fallback
	return Vector3(float(data[0]), float(data[1]), float(data[2]))

func save_game() -> void:
	if not session:
		return
	var data := {
		"cup": cup.records,
		"version": 10, "wallet":wallet.snapshot(), "work":work.snapshot(),
		"taxi_shift":cab.snapshot(), "windscreen":truck.screen.snapshot(), "relay":relay.snapshot(), "assembly_hints":guide.hints, "first_start":guide.started, "ferry_story":{"chapter":story.chapter,"ending":story.ending}, "weather":weather.snapshot(), "third_person":follow.enabled, "basket": world.store.basket, "body_tilt": [truck.rotation.x,truck.rotation.z] if truck.suspension.last.distance_to(truck.position)<0.1 else [], "district": world.sites.state.snapshot(), "glass_condition": glass_condition, "traffic_trips":world.traffic.trip_snapshot(), "traffic": world.traffic.distances, "traffic_speeds": world.traffic.speeds, "rust": truck.rust, "stage": stage, "job_seconds": job_seconds, "beers": life.beers, "cigarettes": life.cigarettes, "bladder": life.bladder, "money": money, "fuel": fuel, "wear": wear, "heat": heat,
		"job": job, "completed": completed, "owned": owned, "installed": installed,
		"paired": shop.paired, "inserted": shop.inserted, "bolts": shop.bolts, "reservoirs": shop.reservoirs, "canisters": shop.canisters, "held": shop.held,
		"items": shop.loose_items().map(func(item): return pack(item.position)),
		"waypoint":pack(waypoint) if waypoint.is_finite() else [], "waypoint_name":waypoint_name,
		"moped": pack(moped.position), "moped_yaw": moped.rotation.y, "riding": riding, "moped_light": moped.beam.visible,
		"truck": pack(truck.position), "truck_yaw": truck.rotation.y, "player": pack(hunter.position),
		"yaw": yaw, "pitch": pitch, "driving": driving, "manual": manual,
		"hood": truck.hood.rotation.x > 0.4, "clock": clock
	}
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		hud.toast("Не удалось записать сохранение")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	if DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
		hud.toast("Не удалось заменить сохранение")

func load_game() -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or int(data.get("version", 0)) not in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
		hud.paragraph("Сохранение не удалось прочитать.")
		return false
	world.store.basket.clear()
	world.store.receipt=""
	cup.restore(data.get("cup",[]))
	world.sites.restore(data.get("district",{}))
	life.clear_action()
	life.beers = maxi(0,int(data.get("beers",0)))
	life.cigarettes = maxi(0,int(data.get("cigarettes",0)))
	life.bladder = clampf(data.get("bladder",28.0),0,100)
	wallet.restore(data.get("wallet",{}),int(data.get("money",500)))
	work.restore(self,data.get("work",{}))
	fuel = clampf(data.get("fuel", 0), 0, 24)
	wear = clampf(data.get("wear", 0), 0, 1)
	heat = clampf(data.get("heat", 20), 20, 130)
	job = clampi(int(data.get("job", -1)), -1, JOBS.size() - 1)
	cab.restore(data.get("taxi_shift",{}))
	cab.active=cab.active and kind()=="taxi"
	if job<0 or cab.active: wallet.agreed=0
	elif wallet.agreed==0:
		# Honour the original amount for a route accepted before the economy update.
		wallet.agreed=[680,910,1190,1650,790,980,1250,1850,1450,1600,470,540,1390,2450][job] if job<14 else wallet.quote(job)
	glass_condition = clampf(data.get("glass_condition",1.0),0,1) if kind() == "glass" else 1.0
	stage = clampi(int(data.get("stage", 0)), 0, JOBS[job].route.size()-1) if job >= 0 else 0
	job_seconds = clampf(data.get("job_seconds", 0), 0, JOBS[job].get("seconds", 0)) if job >= 0 else 0.0
	truck.rust.clear()
	var saved_rust: Dictionary = data.get("rust", {})
	for panel in Pickup.PANELS:
		truck.rust[panel] = clampi(int(saved_rust.get(panel,100)),0,100)
	completed = maxi(0, int(data.get("completed", 0)))
	var saved_owned: Array = data.get("owned", [])
	var saved_installed: Array = data.get("installed", [])
	var saved_bolts: Array = data.get("bolts", [])
	var saved_liquid: Array = data.get("liquid", [])
	for i in owned.size():
		owned[i] = i < saved_owned.size() and bool(saved_owned[i])
		installed[i] = owned[i] and i < saved_installed.size() and bool(saved_installed[i])
	for i in shop.bolts.size():
		shop.bolts[i] = clampi(int(saved_bolts[i]), -1, Workshop.PARTS[i][2]) if i < saved_bolts.size() else -1
		if int(data.get("version")) < 3 and i in [2,7] and shop.bolts[i] == 2:
			shop.bolts[i] = Workshop.PARTS[i][2]
	shop.paired = data.get("paired",false) and shop.bolts[2]<0 and shop.bolts[3]<0
	shop.inserted = clampi(int(data.get("inserted",0)),0,3) if shop.paired else 0
	var saved_reservoirs: Array = data.get("reservoirs", [])
	var saved_canisters: Array = data.get("canisters", [])
	for i in 3:
		var filled := i < saved_liquid.size() and bool(saved_liquid[i])
		if i < 2:
			shop.reservoirs[i] = clampf(saved_reservoirs[i], 0, 100) if i < saved_reservoirs.size() else (100.0 if filled else 0.0)
		shop.canisters[i] = clampf(saved_canisters[i], 0, 100) if i < saved_canisters.size() else 100.0
	var items: Array = shop.loose_items()
	var saved_items: Array = data.get("items", [])
	for i in items.size():
		var home: Vector3 = shop.item_homes[items[i]]
		items[i].position = World.Hills.within_county(unpack(saved_items[i], home)) if i < saved_items.size() else home
		if not items[i].position.is_equal_approx(home):
			items[i].position.y = World.Hills.height(items[i].position) + (0.18 if items[i] in shop.fluids else 0.09)
	shop.held = clampi(int(data.get("held", -1)), -5, Workshop.PARTS.size() - 1)
	shop.refresh()
	shop.tuning.apply(installed)
	truck.suspension.heavy_duty = installed[9]
	props.goodbye = 0
	repair_time = 0
	truck.paint(Color("#4b6955") if installed[5] else Pickup.PAINT)
	truck.position = World.Hills.within_county(unpack(data.get("truck", []), World.GARAGE))
	truck.rotation = Vector3(0,data.get("truck_yaw", PI / 2),0)
	var tilt = data.get("body_tilt",[])
	if tilt is Array and tilt.size()==2 and absf(truck.position.y-World.Hills.height(truck.position))<3:
		truck.rotation.x = clampf(tilt[0],-1,1)
		truck.rotation.z = clampf(tilt[1],-1,1)
	else:
		World.Hills.park_on_ground(truck,1.52)
	truck.reset_suspension()
	last_gate_position = truck.position
	truck.speed = 0
	truck.hood.rotation.x = 1.13 if data.get("hood", false) else 0
	hunter.position = World.Hills.within_county(unpack(data.get("player", []), START))
	hunter.position.y = World.Hills.height(hunter.position)
	yaw = data.get("yaw", 0)
	pitch = data.get("pitch", 0)
	driving = data.get("driving", false)
	moped.reset()
	tracks.reset()
	var pin=data.get("waypoint",[])
	waypoint=unpack(pin,Vector3.INF) if pin is Array else Vector3.INF
	if not waypoint.is_finite() or World.Hills.radius(waypoint)>World.Hills.COUNTY_RADIUS:
		waypoint=Vector3.INF
	waypoint_name=str(data.get("waypoint_name","Моя метка")).left(22) if waypoint.is_finite() else ""
	gear=1
	clutch=1.0
	moped.position = World.Hills.within_county(unpack(data.get("moped", []), Moped.START))
	moped.rotation.y = data.get("moped_yaw", PI / 2)
	World.Hills.park_on_ground(moped,0.82)
	moped.beam.visible = data.get("moped_light", false)
	riding = not driving and data.get("riding", false)
	manual = data.get("manual", false)
	clock = fposmod(float(data.get("clock", 0.19)), 1.0)
	truck.screen.restore(data.get("windscreen",{}))
	story.restore(data.get("ferry_story",{}))
	relay.restore(data.get("relay",{}))
	weather.restore(data.get("weather",{}))
	guide.hints=bool(data.get("assembly_hints",true))
	guide.started=bool(data.get("first_start",shop.assembled() and completed>0))
	guide.refresh_in=0
	follow.enabled=bool(data.get("third_person",false))
	follow.distance=0
	world.update_daylight(clock,weather.air.x,weather.air.z)
	ignition = false
	crank_left = 0
	lift = 0
	jump_speed = 0
	world.store.restore_cart(self,data.get("basket",{}))
	world.traffic.restore(data.get("traffic",[]),data.get("traffic_speeds",[]),truck,moped,hunter.position,data.get("traffic_trips",[]))
	update_contract()
	return true
