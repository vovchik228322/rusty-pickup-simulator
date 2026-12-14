extends SceneTree

const Game := preload("res://game.gd")
const World := preload("res://world.gd")
const Workshop := preload("res://workshop.gd")
const CountyMap:=preload("res://county_map.gd")
const STEP := 1.0 / 60.0

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func look(game: Node3D, at: Vector3) -> void:
	game.update_camera()
	game.camera.look_at(at)

func use(game: Node3D, at: Vector3) -> void:
	look(game, at)
	game.interact()

func drive_for(game: Node3D, seconds: float, throttle: float, turn := 0.0, brake := false) -> void:
	for i in roundi(seconds / STEP):
		game.drive_step(STEP, throttle, turn, false, brake)
		game.tick_engine(STEP)

func set_up_road_test(game:Game, load_fraction:float, initial_speed:float) -> void:
	var truck:=game.truck
	truck.position=Vector3(0,0,360)
	truck.rotation=Vector3.ZERO
	truck.reset_suspension()
	truck.steering=0
	truck.payload=load_fraction
	truck.speed=initial_speed

func stopping_distance(game:Game, wet:float, load_fraction:float, handbrake:bool) -> float:
	set_up_road_test(game,load_fraction,20)
	for i in 600:
		game.truck.drive(STEP,0,0,handbrake,0,0.14,29.5,12,game.moped,wet,not handbrake,false)
		if game.truck.ground_speed()<0.02:
			return 360-game.truck.position.z
	check(false,"Pickup failed to stop within ten seconds")
	return INF

func test_wet_handling(game:Game) -> void:
	game.new_game()
	var dry:=stopping_distance(game,0,0,false)
	var wet:=stopping_distance(game,1,0,false)
	var loaded:=stopping_distance(game,0,0.32,false)
	var hand:=stopping_distance(game,0,0,true)
	print("72 km/h braking distance (m), dry %.2f / wet %.2f / loaded dry %.2f / handbrake %.2f" % [dry,wet,loaded,hand])
	check(dry>18 and dry<27 and wet>dry*1.3,"Dry and wet tyre adhesion at 72 km/h")
	check(loaded>dry*1.06 and hand>dry*1.5,"Payload and rear-only handbrake should extend the stopping distance")
	# A brief keyboard turn at 54 km/h used to keep rotating the powered pickup
	# long after release. Measure sideslip, steering authority and recovery.
	for slush in [0.0,1.0]:
		set_up_road_test(game,0,15)
		game.truck.position=Vector3(-1.5,0,350)
		var peak_slip:=0.0
		for i in 84:
			game.truck.drive(STEP,1,1 if i<24 else 0,false,3,0.14,25.5,12,game.moped,slush,false,true)
			peak_slip=maxf(peak_slip,absf(rad_to_deg(atan2(game.truck.dynamics.sideways,game.truck.speed))))
			if i==23:
				check(-game.truck.rotation.y>deg_to_rad(4),"Steering pulse failed to turn pickup")
			if i==47:
				check(absf(game.truck.dynamics.yaw_rate)<deg_to_rad(4),"Pickup continued rotating after steering release")
		print("54 km/h steering pulse, slush ",slush,", peak slip (deg) ",peak_slip)
		check(peak_slip<2 and absf(game.truck.dynamics.sideways)<0.10,"Powered pickup spun or drifted after steering release")
	var tyre:=game.truck.dynamics
	check(tyre.coefficient(Vector3(0,0,350),1,0.14)>tyre.coefficient(Vector3(4.95,0,350),1,0.14),"Ploughed lane and snowy shoulder have identical grip")
	set_up_road_test(game,0,-2.5)
	for i in 24:
		game.truck.drive(STEP,0,1,false,0,0.14,29.5,12,game.moped)
	check(game.truck.rotation.y>0.05,"Reverse steering should reverse yaw")
	# On the dirt climb a stopped truck holds on the brake and rolls back on release.
	game.truck.position=Vector3(52,0,-347)
	game.truck.position.y=World.Hills.height(game.truck.position)
	var grade:=World.Hills.wheel_profile(game.truck.position,Vector3.RIGHT,1.52).x
	game.truck.rotation=Vector3(atan(grade),-PI/2,0)
	game.truck.reset_suspension()
	game.truck.speed=0
	game.truck.steering=0
	for i in 60:
		game.truck.drive(STEP,0,0,false,0,0.14,29.5,12,game.moped,0,true)
	check(absf(game.truck.position.x-52)<0.02 and game.truck.brake_material.emission_enabled,"Foot brake failed to hold on the incline with ignition off")
	for i in 60:
		game.truck.drive(STEP,0,0,false,0,0.14,29.5,12,game.moped)
	check(game.truck.speed < -0.5 and not game.truck.brake_material.emission_enabled,"Pickup failed to roll back after brake release")
	var screen:=game.truck.screen
	screen.restore({})
	check(game.weather.under_roof(World.GARAGE) and not game.weather.under_roof(game.truck.position),"Roof coverage at garage and on open road")
	for i in 300: screen.advance(STEP,1,0)
	check(screen.water>0.95 and screen.lanes[24]>0.95,"Rain did not accumulate on parked glass")
	game.driving=true
	game.key(KEY_X)
	for i in 38: screen.advance(STEP,1,0)
	check(screen.mode==1 and screen.moving and screen.lanes[24]<0.16 and screen.water>0.95,"Wiper failed to clear the swept area")
	game.save_game()
	screen.restore({})
	check(game.load_game() and screen.mode==1 and screen.moving and screen.lanes[24]<0.16,"Lost wet windshield or moving wiper on load")
	for i in 60: screen.advance(STEP,1,0)
	check(not screen.moving and screen.delay>0,"Intermittent wiper failed to pause")
	game.key(KEY_X)
	screen.advance(STEP,0,0)
	game.key(KEY_X)
	for i in 90: screen.advance(STEP,0,0)
	check(screen.mode==0 and not screen.moving and is_zero_approx(screen.phase),"Blades did not park after switching off")
	for i in 120: screen.advance(STEP,0,12)
	check(screen.water<0.96 and not screen.moving,"Glass failed to dry with wipers off")

func test_taxi_shift_and_privacy(game:Game) -> void:
	game.new_game()
	for i in 2:
		var portrait:MeshInstance3D=game.residents.people[i].get_node("Portrait")
		check(portrait.material_override.albedo_texture==game.residents.FACES[i],"Resident portrait texture mismatch")
	check(not game.residents.people[2].has_node("Portrait"),"Third resident inherited a portrait")
	game.driving=true
	check(not game.start_cab(),"Shift began with unfinished engine")
	for i in game.shop.PARTS.size(): game.shop.bolts[i]=game.shop.PARTS[i][2]
	game.shop.reservoirs.fill(100.0)
	game.key(KEY_T)
	check(game.hud.mode=="cab","Taxi radio shortcut")
	story_button(game,"Выйти на линию")
	check(game.cab.active and game.props.waiting.visible and game.props.taxi_sign.visible,"Failed to clock in")
	var balance:=game.money
	var stops:Dictionary={}
	for i in game.cab.TRIPS.size():
		var origin:=game.destination()
		game.truck.position=origin
		game.truck.speed=2
		game.interact()
		check(game.stage==0,"Moving taxi picked up passenger")
		game.truck.speed=0
		game.interact()
		check(game.stage==1 and game.props.seated.visible and not game.props.waiting.visible,"Taxi boarding")
		var fare:=game.reward_due()
		stops[[origin,game.destination()]]=true
		if i==0:
			check(game.load_game() and game.cab.active and game.stage==1 and game.props.seated.visible and fare==game.reward_due(),"Taxi passenger or fare lost on load")
		game.truck.position=game.destination()
		game.interact()
		balance+=fare
		check(game.money==balance and game.cab.count==i+1 and game.stage==0 and not game.props.seated.visible,"Taxi payment / next call")
	check(stops.size()==game.cab.TRIPS.size(),"Duplicate taxi route")
	game.key(KEY_T)
	story_button(game,"Сойти с линии")
	check(game.job==-1 and not game.props.taxi_sign.visible and not game.cab.active and game.money==balance,"Taxi shift close")
	game.start_private()
	check(game.private_time==0,"Private action began while driving")
	game.driving=false
	game.hunter.position=World.GARAGE
	var clock_before:=game.clock
	game.menu("inventory")
	story_button(game,"Мастурбация")
	check(game.hud.mode=="privacy" and game.hud.overlay.color.a==1,"Garage privacy screen")
	game.key(KEY_ESCAPE)
	check(game.hud.mode.is_empty() and game.clock==clock_before,"Cancel private action")
	game.start_private()
	game._physics_process(3)
	check(game.hud.mode.is_empty() and is_equal_approx(game.clock,clock_before+5.0/1440.0),"Time skip did not finish")
	game.hunter.position=World.DEPOT
	check(not game.can_have_privacy(),"Private action available on the street")

func test_update(game: Game) -> void:
	game.hud.hide_menu()
	game.driving = false
	game.ignition = false
	game.truck.speed = 0
	game.hunter.position = World.GAS + Vector3(-1.4,0,0)
	game.interact()
	check(game.hud.mode == "station", "Station pump could not be opened on foot")
	var cash := game.money
	check(not game.refuel(5), "Station dispensed to distant vehicle")
	game.truck.position = World.GAS + Vector3(-4,0,0)
	game.ignition = true
	check(not game.refuel(5), "Refueled with engine running")
	game.ignition = false
	game.fuel = 18.5
	game.money = 2
	check(not game.refuel(1) and game.money == 2, "Unfunded fuel purchase")
	game.money = cash
	check(game.refuel(5) and game.money == cash-15, "Five-litre purchase")
	check(game.refuel(24) and game.fuel == 24 and game.money == cash-17, "Partial final litre was overcharged")
	check(not game.refuel(1) and game.money == cash-17, "Full tank charged again")
	game.hud.hide_menu()
	game.truck.position = World.DEPOT
	check(game.accept(3) and not game.truck.cargo.visible, "Backhaul started with cargo")
	game.driving = true
	game.truck.position = World.STOPS[1]
	game.interact()
	check(game.stage == 1 and game.truck.cargo.visible and game.money == cash-17, "Load at sawmill")
	game.stage = 0
	check(game.load_game() and game.stage == 1 and game.truck.cargo.visible, "Lost backhaul stage")
	game.truck.position = World.STOPS[0]
	game.interact()
	check(game.job == -1 and not game.deliver() and game.money == cash-17+790, "Backhaul reward")
	game.truck.position = World.DEPOT
	check(game.accept(4) and game.papers.visible, "Courier paperwork missing")
	game.truck.position = game.current_step()[0]
	game.interact()
	check(game.stage == 0, "Signed from inside pickup")
	game.driving = false
	for i in 2:
		game.hunter.position = game.current_step()[0]
		game.interact()
	check(game.job == -1 and game.money == cash-17+790+260, "Courier route failed")
	game.truck.position = World.DEPOT
	check(game.accept(5), "Timed contract unavailable")
	game.tick_contract(30)
	game.save_game()
	game.job_seconds = 0
	check(game.load_game() and game.job_seconds == 60, "Timer lost on load")
	game.tick_contract(61)
	check(game.job == -1 and not game.beacon.visible and not game.truck.cargo.visible, "Expired order still active")
	check(game.accept(5), "Failed contract could not be retried")
	game.truck.position = game.current_step()[0]
	game.driving = true
	game.interact()
	check(game.money == cash-17+790+260+420, "Timed job failed to pay")
	game.recover()
	game.truck.hood.rotation.x = 0
	game.hunter.position = game.truck.to_global(Vector3(0,0,-3.15))
	await physics_frame
	look(game,game.truck.to_global(Vector3(0,1.3,-1.7)))
	game.key(KEY_K)
	check(game.truck.rust.get("Hood", 100) == 75, "Failed to target and sand hood")
	game.load_game()
	look(game,game.truck.to_global(Vector3(0,1.3,-1.7)))
	for i in 4:
		game.key(KEY_K)
	var hood_mat: ShaderMaterial = game.truck.hood.get_surface_override_material(game.truck.paint_surfaces[game.truck.hood][0])
	check(hood_mat.get_shader_parameter("rust_remaining") == 0.0 and game.truck.rust.get("Body",100) == 100, "Sanding affected incorrect materials")
	game.truck.paint(Color.SEA_GREEN)
	check(game.load_game() and game.truck.rust.get("Hood") == 0, "Rust removal did not survive load")
	var foot := Vector3(0,0,-30)
	game.life.advance(STEP, foot, 0, true)
	check(game.life.splash.emitting and game.life.splash.position.y < 0.08 and game.life.splash.position.z < foot.z - 1.4, "No road impact")
	foot = World.GARAGE + Vector3(0,0,-6.2)
	game.life.advance(STEP, foot, 0, true)
	check(game.life.splash.emitting and game.life.splash.position.y > 0.5 and game.life.splash.direction.z > 0.6, "Wall did not interrupt arc or deflect droplets")
	game.life.advance(STEP, foot, 0, false)
	check(not game.life.splash.emitting and not game.life.stream.visible, "Splash continued after release")

func test_county(game: Game) -> void:
	game.recover()
	game.truck.position = World.DEPOT
	check(game.accept(6) and game.props.waiting.visible, "Passenger not waiting")
	game.truck.position = game.destination()
	game.driving = false
	check(not game.deliver(), "Taxi accepted passenger without driver")
	game.driving = true
	game.truck.speed = 3
	check(not game.deliver(), "Boarded a moving pickup")
	game.truck.speed = 0
	game.interact()
	check(game.props.seated.visible and not game.props.waiting.visible, "Passenger failed to board cab")
	check(game.load_game() and game.props.seated.visible, "Passenger lost on reload")
	var balance := game.money
	game.truck.position = game.destination()
	game.interact()
	check(game.job == -1 and game.money == balance+590 and not game.props.seated.visible and game.props.waiting.visible, "Taxi dropoff")
	game.truck.position = World.DEPOT
	check(game.accept(7), "Sprint failed to start")
	var gate := game.destination()
	game.last_gate_position = gate+Vector3(-8,0,1)
	game.truck.position = gate+Vector3(-8,0,-1)
	game.tick_contract(STEP)
	check(game.stage == 0 and not game.deliver(), "Rally accepted missed gate or manual delivery")
	game.last_gate_position = gate+Vector3.FORWARD
	game.truck.position = gate+Vector3.BACK
	game.tick_contract(STEP)
	check(game.stage == 0, "Rally accepted wrong direction")
	for i in 4:
		gate = game.destination()
		var travel := Vector3.FORWARD if i<2 else Vector3.RIGHT
		game.last_gate_position = gate-travel
		game.truck.position = gate+travel
		game.tick_contract(STEP)
		if i == 2:
			check(game.load_game() and game.stage == 3 and game.props.gate.visible, "Lost hill checkpoint")
	check(game.job == -1 and game.money == balance+590+860, "Rally finish payout")
	game.truck.position = World.DEPOT
	check(game.accept(8) and game.world.traffic.stranded.visible, "Breakdown unavailable")
	game.driving = false
	game.hunter.position = game.destination()
	game.interact()
	check(game.stage == 1 and not game.props.tools_case.visible, "Starting kit not collected")
	game.hunter.position = game.destination()
	game.work_on_engine(2,true)
	game.work_on_engine(STEP,false)
	check(game.repair_time == 0, "Interrupted roadside repair retained progress")
	game.work_on_engine(3.1,true)
	check(game.job == -1 and game.money == balance+590+860+670 and game.world.traffic.recently_repaired, "Roadside assist payout")
	game.recover()
	var money_before := game.money
	game.restore_body()
	game.restore_body()
	check(game.money == money_before-150 and game.truck.rust.values().all(func(v): return v==0), "Body restoration or repeat charge failed")
	game.hud.hide_menu()
	# Finance the last kit by taking the first day's featured job.
	game.truck.position=World.DEPOT
	check(game.accept(1) and game.reward_due()==625,"First featured freight rate incorrect")
	game.truck.position=game.destination()
	var before_sawmill:=game.money
	check(game.deliver() and game.money==before_sawmill+625,"Featured job bonus missing")
	game.recover()
	for id in [3,4,6,7,8]:
		check(game.purchase(id) and game.fit(id) and game.shop.tuning.kits[id].is_visible_in_tree(), "Failed to fit visible kit %d" % id)
	check(game.load_game() and game.installed[8] and game.shop.tuning.kits[8].is_visible_in_tree(), "Lost fitted oil cooler")
	game.ignition = true
	game.fuel = 22
	game.tick_engine(1)
	check(is_equal_approx(22-game.fuel,0.008*1.3*0.82), "Economy ignition did not reduce turbo fuel use")
	game.heat = 65
	game.tick_engine(10)
	check(game.heat < 72, "Oil cooler did not reduce engine temperature")
	game.driving = true
	game.truck.position = Vector3(28,0,World.ROAD_Z)
	game.truck.rotation = Vector3(0,-PI/2,0)
	var uphill_pitch:=0.0
	for frame in 300:
		drive_for(game,STEP,1)
		uphill_pitch=maxf(uphill_pitch,game.truck.rotation.x)
	check(game.truck.position.x > 45 and game.truck.position.y > 1 and uphill_pitch > 0.02, "Pickup failed to climb dirt ridge")
	game.moped.position = Vector3(53,0,World.ROAD_Z+3)
	game.moped.rotation.y = -PI/2
	game.moped.ride(STEP,1,0,false,game.truck)
	check(game.moped.position.y > 2 and game.moped.rotation.x > 0, "Moped not following hill surface")
	game.driving = false
	game.hunter.position = Vector3(177,0,World.ROAD_Z)
	game.walk_step(STEP)
	check(is_equal_approx(game.hunter.position.y,14), "Player not standing on hill crest")
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(game.hunter.position+Vector3.UP*2,game.hunter.position-Vector3.UP*2)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y-14)<0.02, "Road collision does not follow crest")
	var traffic := game.world.traffic
	var parked: Vector3 = traffic.cars[0].position+Vector3.FORWARD*10
	game.truck.position = parked
	game.truck.rotation = Vector3.ZERO
	for i in 150:
		traffic.advance(STEP,game.truck,game.moped,game.hunter.position,true)
	check(traffic.speeds[0] == 0 and traffic.cars[0].position.distance_to(parked)>3.9, "Driver failed to stop ahead of pickup")
	game.truck.position.x += 8
	for i in 90:
		traffic.advance(STEP,game.truck,game.moped,game.hunter.position,true)
	check(traffic.speeds[0]>2 and game.world.blocked(traffic.cars[0].position,0.3), "Traffic did not resume or had no collision")
	var saved_car := traffic.cars[0].position
	game.save_game()
	traffic.distances[0] = 220
	traffic.place(0)
	check(game.load_game() and traffic.cars[0].position.is_equal_approx(saved_car), "Traffic position not restored")

func test_drivetrain_and_store(game: Game) -> void:
	var road := Vector3(0,0,320)
	var truck := game.truck
	game.hud.hide_menu()
	game.riding=false
	game.driving=true
	game.ignition=false
	game.world.obstacles.append(Rect2(-4,road.z-0.4,8,0.4))
	var previous := -1.0
	for approach in [1.0,5.0,14.0,24.0,-14.0]:
		truck.position=road+Vector3.BACK*2.35
		truck.rotation=Vector3(0,PI if approach<0 else 0.0,0)
		truck.suspension.reset()
		truck.last_contact_normal=Vector3.ZERO
		truck.speed=approach
		game.wear=0
		game.drive_step(STEP,0,0,false)
		check(is_zero_approx(game.wear) if approach==1 else game.wear>0,"Impact threshold or reverse collision failed")
		if approach>0:
			check(game.wear>previous,"Faster impact should cause more damage")
			previous=game.wear
	truck.position=road+Vector3.BACK*1.35
	truck.rotation=Vector3(0,deg_to_rad(68),0)
	truck.reset_suspension()
	truck.speed=14
	game.wear=0
	game.drive_step(STEP,0,0,false)
	check(truck.speed>8 and game.wear>0 and game.wear<0.03,"Sideswipe did not retain tangential speed or scale damage by angle")
	game.world.obstacles.pop_back()
	var traffic := game.world.traffic
	var npc := traffic.cars[0]
	traffic.speeds[0]=9
	var tail_damage := 0.0
	for head_on in [false,true]:
		truck.rotation=Vector3(0,npc.rotation.y+(PI if head_on else 0.0),0)
		truck.position=npc.to_global(Vector3(0,0,-4.24 if head_on else 4.24))
		truck.suspension.reset()
		truck.last_contact_normal=Vector3.ZERO
		truck.speed=13
		game.wear=0
		game.drive_step(STEP,0,0,false)
		if head_on:
			check(game.wear>tail_damage*5,"Head-on relative speed not applied")
		else:
			tail_damage=game.wear
			check(tail_damage>0,"Rear contact not registered")
	# Drive over the marked shop ramps using the normal game-step entry point.
	truck.position=Vector3(-6,0,-120.37)
	truck.rotation=Vector3(0,PI/2,0)
	truck.reset_suspension()
	truck.speed=4.0
	game.ignition=true
	var stagger := 0.0
	for i in 100:
		game.drive_step(STEP,0.45,0,false)
		stagger=maxf(stagger,absf(truck.suspension.travel[0]-truck.suspension.travel[1]))
	check(truck.position.x<-12 and stagger>0.065,"Staggered ramps did not articulate the front wheels")
	game.ignition=false
	var models := {}
	for car in traffic.cars:
		models[car.get_meta("model")]=true
		check(car.get_meta("wheels").size()==4,"Incomplete traffic vehicle")
	check(models.size()==6,"Traffic body types are repeated")
	truck.position=Vector3(0,0,180)
	truck.rotation=Vector3.ZERO
	truck.suspension.reset()
	for i in 180:
		truck.suspension.advance(truck,STEP,0,0,0.32)
	check(truck.suspension.travel[2]>truck.suspension.travel[0]+0.02,"Load failed to compress the rear suspension")
	var stock_travel := truck.suspension.travel[2]
	truck.suspension.heavy_duty=true
	for i in 180:
		truck.suspension.advance(truck,STEP,0,0,0.32)
	check(truck.suspension.travel[2]<stock_travel-0.003,"Heavy springs have no effect")
	truck.suspension.heavy_duty=false
	truck.position=Vector3(-150,0,109)
	World.Hills.park_on_ground(truck,1.52)
	truck.suspension.reset()
	for i in 180:
		truck.suspension.advance(truck,STEP,0,0,0)
	truck.position.y+=0.12
	truck.suspension.advance(truck,STEP,0,0,0)
	var first_y := truck.position.y
	for i in 180:
		truck.suspension.advance(truck,STEP,0,0,0)
	check(truck.position.y<first_y-0.04 and absf(truck.suspension.velocity)<0.02,"Spring-damper failed to settle")
	check(Array(truck.suspension.travel).max()-Array(truck.suspension.travel).min()>0.001,"Wheels do not travel independently")
	var store := game.world.store
	game.driving=false
	game.riding=false
	game.money=1000
	game.owned[9]=false
	game.installed[9]=false
	game.shop.canisters[0]=65
	var beers := game.life.beers
	for z in range(-1,7):
		check(game.can_walk(store.to_global(Vector3(0,0,z))),"Store aisle blocked")
	game.hunter.position=store.to_global(store.AISLES[0])
	game.update_camera()
	game.interact()
	check(game.hud.mode=="parts","Shelf did not open its department")
	check(store.adjust(game,9,1) and not store.adjust(game,9,1),"Duplicate kit allowed")
	check(store.adjust(game,store.OIL,2) and not store.adjust(game,store.OIL,1),"Reservoir limit ignored")
	check(store.adjust(game,store.BEER,3) and store.adjust(game,store.BEER,-1),"Cart quantities failed")
	store.basket.clear()
	check(game.load_game() and store.total()==804,"Unpaid basket lost on reload")
	check(not store.checkout(game) and game.money==1000,"Charged away from till")
	game.hud.hide_menu()
	game.hunter.position=store.to_global(store.COUNTER)
	game.update_camera()
	game.interact()
	check(game.hud.mode=="checkout","Counter inaccessible")
	game.money=100
	check(not store.checkout(game) and not game.owned[9] and store.basket.size()==3,"Insufficient payment partially applied")
	game.money=1000
	check(store.checkout(game) and game.money==196 and game.life.beers==beers+2 and game.shop.canisters[0]==100 and game.owned[9],"Mixed purchase or change incorrect")
	check(not store.checkout(game),"Repeated checkout charged twice")
	truck.position=World.GARAGE
	check(game.fit(9) and truck.suspension.heavy_duty,"Purchased suspension could not be installed")
	game.installed[9]=false
	check(game.load_game() and game.installed[9] and truck.suspension.heavy_duty,"Suspension kit lost on load")

func test_district(game: Game) -> void:
	var sites := game.world.sites
	var state := sites.state
	var balance := game.money
	game.driving = false
	game.riding = false
	game.truck.position = World.GARAGE
	for site in [World.Sites.POST,World.Sites.WATER]:
		for z in range(-1,8):
			check(game.can_walk(site+Vector3(0,0,z)), "Entrance or central aisle blocked")
		check(not game.can_walk(site+Vector3(-5,0,0)), "Site wall can be walked through")
	game.hunter.position = World.Sites.POST+World.Sites.DESK
	game.interact()
	check(game.hud.mode=="post" and not game.can_accept(12,"post"),"Post counter lists wrong work")
	game.hud.hide_menu()
	check(game.accept(10,"post"),"Local mail unavailable without the pickup")
	game.hunter.position=World.Sites.PRESS
	game.interact()
	check(game.stage==1 and state.records["post.press"].value==1,"Press did not register outgoing mail")
	var copy := state.snapshot()
	copy.objects["post.press"].value=99
	check(not state.apply("post.press","stamp",0) and state.records["post.press"].value==1,"Stale command or snapshot mutated live state")
	check(game.load_game() and game.job==10 and game.stage==1 and state.records["post.press"].value==1,"Lost mailed letters or stage on reload")
	for i in 2:
		game.hunter.position=game.destination()
		game.interact()
	check(game.job==-1 and game.money==balance+230,"Mail payment missing")
	game.hunter.position=World.Sites.WATER+World.Sites.DESK
	game.interact()
	check(game.hud.mode=="water" and game.can_accept(11,"water") and not game.can_accept(12,"water"),"Pump counter did not distinguish freight and field work")
	game.hud.hide_menu()
	check(game.accept(11,"water"),"Pump inspection unavailable")
	game.hunter.position=World.Sites.SWITCH
	game.interact()
	check(game.stage==0 and state.records["water.pump"].value==0,"Dry pump started")
	game.hunter.position=World.Sites.VALVE
	game.interact()
	check(game.stage==1 and state.records["water.pump"].value==1,"Line was not primed")
	check(game.load_game() and game.stage==1 and state.records["water.pump"].value==1,"Pump state lost on reload")
	game.hunter.position=World.Sites.SWITCH
	game.interact()
	game.hunter.position=World.Sites.OUTLET
	game.interact()
	check(game.job==-1 and game.money==balance+410 and sites.outlet_flow.emitting,"Pump test failed or paid incorrectly")
	game.truck.position=World.Sites.DOCK
	game.hunter.position=World.Sites.WATER+World.Sites.DESK
	check(game.accept(12,"water"),"Flange shipment unavailable with assembled truck")
	game.driving=true
	for i in 2:
		game.truck.position=game.destination()
		game.truck.speed=0
		game.interact()
		check(game.truck.cargo.visible==(i==0),"Crate does not follow flange shipment")
	game.driving=false
	game.hunter.position=World.Sites.PRESS
	game.interact()
	game.interact()
	check(game.money==balance+1110 and game.job==-1,"Freight paid twice or not at all")
	state.restore({})
	check(state.records["post.press"].value==0 and state.records["water.pump"].value==0,"Missing snapshot did not default to fresh state")

func test_glass(game: Game) -> void:
	game.driving = true
	game.ignition = true
	game.truck.position = World.DEPOT
	check(game.accept(9) and game.props.rack.visible and game.intact_panes()==8,"Glass rack not loaded")
	game.truck.position = Vector3(2,0,350)
	game.truck.rotation = Vector3.ZERO
	game.truck.speed = 14
	for i in 180:
		game.drive_step(STEP,1,0,false)
	check(game.reward_due()==800 and game.glass_condition==1,"Smooth highway damaged glass")
	game.truck.position = game.destination()
	game.truck.speed = 0
	var balance := game.money
	game.interact()
	check(game.money==balance+800 and not game.props.rack.visible,"Intact shipment payout")
	game.truck.position = World.DEPOT
	check(game.accept(9),"Fragile job could not be repeated")
	var field := Vector3(-108,0,-195)
	game.truck.position = field
	World.Hills.park_on_ground(game.truck,1.52)
	game.truck.rotation.y = -0.65
	game.truck.speed = 18
	for i in 180:
		game.drive_step(STEP,0,0,false)
		if game.intact_panes()<8:
			break
	check(game.job==9 and game.intact_panes()>0 and game.intact_panes()<8,"Fast field crossing did not damage shipment")
	var remaining := game.intact_panes()
	game.save_game()
	game.glass_condition = 1
	check(game.load_game() and game.intact_panes()==remaining and not game.props.panes[7].visible,"Broken sheets lost on reload")
	balance = game.money
	game.truck.position = game.destination()
	game.interact()
	check(game.money==balance+80*remaining and not game.deliver(),"Partial shipment payout")
	game.truck.position = World.DEPOT
	game.accept(9)
	game.truck.bump_acceleration = 0
	balance = game.money
	for i in 4:
		if game.job>=0:
			game.shake_glass(STEP,13)
	check(game.job==-1 and game.money==balance and not game.props.rack.visible,"Wrecked cargo still payable")

func test_fields_and_reverse(game: Game) -> void:
	var road_distance := 0.0
	for x: float in [2,-150]:
		var start := Vector3(x,0,105)
		game.truck.position = start
		game.truck.position.y = World.Hills.height(start)
		game.truck.rotation = Vector3(0,PI,0)
		game.truck.speed = 0
		game.ignition = true
		var peak_roll := 0.0
		for i in 720:
			game.drive_step(STEP,1,0,false)
			peak_roll = maxf(peak_roll,absf(game.truck.rotation.z))
		var distance := game.truck.position.z-start.z
		if x == 2:
			road_distance = distance
			check(peak_roll < 0.001 and road_distance > 160,"Highway crossing impeded")
		else:
			check(distance > 12 and distance < road_distance*0.65,"Field should be traversable but slower than the highway")
			check(peak_roll > 0.15 and absf(game.truck.position.x-x)>0.25,"No sidehill roll or drift")
	await physics_frame
	for point: Vector3 in [Vector3(-150,0,105),Vector3(187.2,0,-184.7),Vector3(1280.5,0,830.2),Vector3(-999,0,-1101)]:
		point.y = World.Hills.height(point)
		var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*0.4,point-Vector3.UP*0.4)
		var hit := game.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and absf(hit.position.y-point.y)<0.008,"Rendered terrain collider and wheel height disagree")
		game.hunter.position = point+Vector3.UP
		game.walk_step(STEP)
		check(absf(game.hunter.position.y-point.y)<0.008,"Walking did not follow field")
	for pad: Vector3 in [World.GARAGE,World.SHOP,World.GAS,World.DEPOT,World.STOPS[0],World.STOPS[1],World.STOPS[2]]:
		check(is_zero_approx(World.Hills.height(pad)),"Terrain intrudes into a mission site")

	# A 0.6 save can contain a pickup and dropped items on formerly level ground.
	var old_field := Vector3(-172,0,131)
	game.truck.position = old_field
	game.shop.bench[0].position = old_field+Vector3.UP*0.09
	game.moped.position = old_field+Vector3.RIGHT*4
	game.save_game()
	check(game.load_game() and is_equal_approx(game.truck.position.y,World.Hills.height(old_field)), "Parked pickup did not settle on new relief")
	check(is_equal_approx(game.shop.bench[0].position.y,World.Hills.height(old_field)+0.09),"Saved part stranded under new terrain")
	check(is_equal_approx(game.moped.position.y,World.Hills.height(game.moped.position)) and absf(game.moped.rotation.x)+absf(game.moped.rotation.z)>0.01, "Saved moped missing hillside attitude")

	game.riding = true
	game.driving = false
	game.truck.position = World.GARAGE
	var bike := game.moped
	bike.position = Vector3(2,0,240)
	bike.rotation = Vector3.ZERO
	bike.speed = 4.5
	var start := bike.position
	for i in 30:
		bike.ride(STEP,-1,0,false,game.truck)
	check(bike.speed < 0.1 and bike.position.z < start.z,"S failed to brake forward motion")
	var stop := bike.position
	for i in 170:
		bike.ride(STEP,-1,0,false,game.truck)
	check(is_equal_approx(bike.speed,-bike.REVERSE_LIMIT) and bike.position.z-stop.z>4,"S failed to engage limited reverse")
	bike.ride(STEP,-1,1,false,game.truck)
	check(bike.rotation.y>0,"Reverse steering sign incorrect")
	game.update_hud()
	check(game.hud.details.text.contains("Задний ход"),"Reverse HUD missing")
	game.key(KEY_F)
	check(game.riding,"Dismounted while reversing")
	for i in 50:
		bike.ride(STEP,-1,0,true,game.truck)
	check(is_zero_approx(bike.speed),"Space did not hold stopped against reverse input")
	game.truck.position = Vector3(2,0,250)
	game.truck.rotation = Vector3.ZERO
	bike.position = Vector3(2,0,246)
	bike.rotation = Vector3.ZERO
	for i in 160:
		bike.ride(STEP,-1,0,false,game.truck)
	check(bike.speed==0 and bike.position.z<247,"Reversed through parked pickup")
	for i in 60:
		bike.ride(STEP,1,0,false,game.truck)
	check(bike.speed>1 and bike.position.z<246,"Could not drive away from obstacle")

func story_button(game: Game, caption: String) -> void:
	for control in game.hud.content.get_children():
		if control is Button and control.text.begins_with(caption) and not control.disabled:
			control.pressed.emit()
			return
	check(false,"Missing enabled story button: "+caption)

func test_weather_camera_story(game: Game) -> void:
	game.new_game()
	var weather:=game.weather
	weather.rng.seed=1804
	for i in 66:
		weather.advance(1)
	check(weather.target!=weather.CLEAR and weather.blend>0 and weather.blend<1,"First weather front did not arrive gradually")
	weather.restore({"target":weather.SNOW,"blend":0,"remaining":100,"rng":"1804"})
	for i in 42:
		weather.advance(1)
	weather.render_weather(game)
	check(weather.air.y>0.99 and weather.wetness>0.55 and weather.drops.visible and weather.patter.playing,"Snowfall or slush accumulation failed")
	check(weather.patter.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Winter wind track not looped")
	await create_timer(0.10).timeout
	var rain:=weather.snapshot()
	var moisture:=weather.wetness
	for i in 100:
		weather.advance(1)
	var next_front:=weather.snapshot()
	weather.restore(rain)
	for i in 100:
		weather.advance(1)
	check(weather.snapshot()==next_front,"Weather sequence changed across save and restore")
	weather.restore({"target":weather.CLEAR,"remaining":190,"wetness":moisture})
	weather.advance(10)
	check(weather.wetness<moisture and weather.wetness>0,"Wet road failed to dry gradually")
	game.hunter.position=Vector3(24.28,0,9.0)
	game.yaw=PI/2
	game.pitch=0
	await physics_frame
	game.key(KEY_V)
	check(game.follow.enabled and game.camera.position.x<24.98 and game.camera.position.x>24.28,"Chase camera crossed garage wall")
	game.hunter.position=Vector3(2,0,-160)
	game.update_camera(1)
	check(game.follow.avatar.visible and game.camera.position.distance_to(game.hands.position)>2,"On-foot third person missing")
	game.riding=true
	game.update_camera(1)
	for steer in [-1,0,1]:
		game.moped.fork.rotation.y=-0.46*steer
		game.moped.frame.rotation.z=-0.21*steer
		game.update_camera()
		for i in 2:
			var grip:=game.moped.fork.to_global(Vector3((i*2-1)*0.281,1.02,0.316))
			check(game.follow.hands[i].to_global(game.follow.PALM).distance_to(grip)<0.02,"Moped glove missed grip")
			var peg:=game.moped.frame.to_global(Vector3((i*2-1)*0.195,0.451,0.095))
			check(game.follow.boots[i].global_position.distance_to(peg)<0.02,"Rider missed footrest")
	game.moped.fork.rotation.y=0
	game.moped.frame.rotation.z=0
	game.riding=false
	game.driving=true
	game.truck.position=Vector3(2,0,-130)
	game.update_camera(1)
	check(game.camera.position.distance_to(game.truck.position)>4 and game.follow.avatar.position.distance_to(game.truck.position)<1,"Pickup chase camera missing")
	for steer in [-1,0,1]:
		game.truck.steering=steer
		game.update_camera()
		for i in 2:
			var palm:=game.truck.to_local(game.follow.hands[i].to_global(game.follow.PALM))
			var offset:=palm-game.truck.steering_wheel.position
			check(absf(Vector2(offset.x,offset.y).length()-0.193)<0.02 and absf(offset.z)<0.04,"Driver missed the steering wheel")
	game.truck.steering=0
	game.save_game()
	game.follow.enabled=false
	check(game.load_game() and game.follow.enabled and is_equal_approx(game.weather.wetness,moisture-0.048),"Camera and weather did not survive load")
	game.key(KEY_V)
	check(game.follow.avatar.visible and not game.camera.get_cull_mask_value(game.follow.BODY_LAYER) and game.camera.position.is_equal_approx(game.hands.position),"First-person cab camera failed to isolate arms")
	game.driving=false
	game.truck.position=World.GARAGE
	var story:=game.story
	var cash:=game.money
	for i in 6:
		game.hunter.position=story.point()+Vector3(0,0,0.3)
		check(game.can_walk(game.hunter.position),"Story interaction point blocked at chapter %d" % i)
		game.update_camera()
		game.key(KEY_E)
		check(game.hud.mode=="story","Story inaccessible through E at chapter %d" % i)
		match i:
			0: story_button(game,"Взять письмо")
			1: story_button(game,"Переписать")
			2:
				story_button(game,"Снять")
				story.restore({})
				check(game.load_game() and story.chapter==3 and story.receiver.visible,"Story did not resume at tuning bench")
			3:
				story_button(game,"90,2")
				check(story.chapter==3 and game.hud.mode=="story","Wrong frequency solved tuning")
				story_button(game,"92,7")
				await create_timer(0.10).timeout
			4:
				story.act(game,i,0)
				check(story.chapter==i and not story.cargo.visible,"Loaded unassembled pickup")
				for part in Workshop.PARTS.size():
					game.shop.bolts[part]=Workshop.PARTS[part][2]
				game.shop.reservoirs.fill(100.0)
				game.menu("story")
				story_button(game,"Закрепить")
				check(story.cargo.visible,"Story freight missing from pickup bed")
			5:
				story.act(game,i,1)
				check(story.chapter==i and game.money==cash,"Remote truck accepted at pier")
				game.truck.position=story.PIER+Vector3(3,0,2)
				game.menu("story")
				story_button(game,"Два зелёных")
				await create_timer(0.10).timeout
				check(story.ending==2 and game.money==cash+story.PAY and not story.cargo.visible,"Ferry delivery did not pay or unload")
				story.act(game,i,1)
				check(game.load_game() and story.ending==2 and game.money==cash+story.PAY,"Ending replay paid twice or lost on load")
				story.pulse=0
				story.advance(0.35)
				check(not story.lantern.visible,"Missing pause between green flashes")
				story.advance(0.25)
				check(story.lantern.visible,"Missing second green flash")
				story.restore({"chapter":5})
				game.menu("story")
				story_button(game,"Длинный")
				await create_timer(0.10).timeout
				story.pulse=0
				story.advance(1.5)
				check(story.ending==1 and story.lantern.visible,"Amber beacon did not hold long flash")
		check(story.chapter==i+1,"Story failed to advance chapter %d" % i)
	game.new_game()
	check(story.chapter==0 and not story.lantern.visible and not game.follow.enabled and weather.drops.visible and weather.target==weather.SNOW,"New game retained ending, camera or previous weather")

func test_first_start_guide(game:Game) -> void:
	game.new_game()
	var guide:=game.guide
	game.key(KEY_G)
	check(game.hud.mode=="guide","G did not open guide")
	story_button(game,"Подсказки")
	check(game.load_game() and not guide.hints,"Hint setting lost after load")
	story_button(game,"Подсказки")
	game.key(KEY_G)
	check(game.hud.mode.is_empty(),"G did not return to game")
	game.shop.take(6)
	check(guide.next(game).action=="drop","Missing dependency guidance for a loose head")
	game.drop_item()
	game.shop.return_items()
	game.truck.hood.rotation.x=0
	var seen:Dictionary={}
	for i in 200:
		var step:=guide.next(game)
		var action:String=step.action
		seen[action]=seen.get(action,0)+1
		var point:Vector3=step.point
		if point.is_finite():
			# Approach the bench from its aisle and the engine from its accessible left fender.
			var at:=World.GARAGE+Vector3(-2.2,0,1.55)
			if action in ["take","pair","fluid","wrench"]:
				at=Vector3(World.GARAGE.x+2.7,0,point.z) if point.x>World.GARAGE.x+3.8 else point+Vector3(0,0,0.6)
				at.y=0
				if not game.can_walk(at):
					at=World.GARAGE+Vector3(-2.2,0,1.55)
			if action=="seat":
				at=game.truck.to_global(Vector3(-1.6,0,0))
			game.hunter.position=at
			look(game,point)
		match action:
			"drop": game.key(KEY_Q)
			"seat": game.key(KEY_F)
			"start": game.key(KEY_I)
			"crank": game.tick_engine(game.truck.motor.CRANK_TIME+0.01)
			"running": break
			_: game.key(KEY_E)
		if seen[action]>60:
			check(false,"Assembly guide stalled at %s: %s (%s)"%[action,step.title,game.target])
			break
	check(game.ignition and guide.started,"Following the guide did not start the engine")
	check(seen.get("pair",0)==1 and seen.get("mount",0)==17 and seen.get("pour",0)==3,"Guide skipped piston or liquid steps")
	guide.update(game,1)
	check(not game.hud.guide_panel.visible and not guide.marker.visible,"Hint remained over driving HUD")
	check(game.load_game() and guide.started,"First start forgotten on reload")
	game.new_game()
	guide.update(game,1)
	check(game.hud.guide_panel.visible and guide.marker.visible and not guide.started,"New game did not restore initial help")

func test_local_traffic_and_ground(game:Game) -> void:
	game.new_game()
	var traffic:=game.world.traffic
	var focus:=Vector3(223,0,World.ROAD_Z)
	game.hunter.position=focus
	game.yaw=0
	game.update_camera()
	for car in traffic.cars: car.hide()
	for i in 12:
		traffic.populate(0.7,focus,game.camera,game.truck,game.moped)
	var count:=0
	for i in traffic.cars.size():
		var car:=traffic.cars[i]
		if not car.visible: continue
		count+=1
		check(traffic.routes[i]>=2 and car.position.distance_to(focus)>40 and car.position.distance_to(focus)<158,"Traffic spawned outside road neighborhood")
		check(not game.camera.is_position_in_frustum(car.position+Vector3.UP),"Traffic popped into view")
	check(count>0,"No traffic near the ridge road")
	var trips:=traffic.trip_snapshot()
	game.save_game()
	check(game.load_game() and traffic.trip_snapshot()==trips,"Active trips did not survive load")
	traffic.populate(1.0,Vector3(870,0,-920),game.camera,game.truck,game.moped)
	check(traffic.cars.all(func(car):return not car.visible),"Remote cars kept simulating")
	check(not traffic.blocked(traffic.cars[0].position,0.2),"Inactive traffic blocks a lane")
	var coast:Array[float]=[]
	# Both reference patches are level. Use the same entry speed and no engine torque.
	for sample in [[Vector3(0,0,320),0.0],[Vector3(-53,0,-441),0.0],[Vector3(-53,0,-441),1.0]]:
		game.truck.position=sample[0]
		game.truck.rotation=Vector3.ZERO
		game.truck.speed=18
		game.truck.reset_suspension()
		game.truck.drive(STEP,0,0,false,3.9,0.14,8.5,12,game.moped,sample[1])
		check(game.truck.speed>17.7,"Speed snapped to a surface limit on entry")
		for i in 29: game.truck.drive(STEP,0,0,false,3.9,0.14,8.5,12,game.moped,sample[1])
		coast.append(game.truck.speed)
	check(coast[0]>coast[1]+0.3 and coast[1]>coast[2]+0.2,"Grass and moisture did not increase coasting losses")

func test_relay_job(game:Game) -> void:
	game.new_game()
	var relay:=game.relay
	var balance:=game.money
	game.hunter.position=World.DEPOT
	game.key(KEY_E)
	story_button(game,"Диспетчер")
	story_button(game,"Взять письмо")
	game.hunter.position=relay.MAIL
	game.key(KEY_E)
	story_button(game,"Забрать пломбу")
	game.hunter.position=relay.YARD
	game.update_camera()
	game.key(KEY_E)
	story_button(game,"Включить считыватель")
	check(relay.stage==3 and relay.equipped,"Mission did not issue pulse tool")
	game.hunter.position+=Vector3.RIGHT*55
	game.update_camera()
	relay.advance(game,STEP)
	check(relay.stage==2 and game.money==balance,"Failed shift could not be retried")
	game.hunter.position=relay.YARD
	game.update_camera()
	game.key(KEY_E)
	story_button(game,"Включить считыватель")
	await physics_frame
	# Standing clear of the stacks gives sight of each wave through the normal crosshair.
	game.hunter.position=relay.YARD+Vector3(0,0,6.8)
	for i in 4:
		for hit in 2:
			relay.advance(game,0.26)
			game.update_camera()
			var eye:Vector3=game.camera.position
			var dir:=eye.direction_to(relay.drones[i].position)
			game.yaw=atan2(-dir.x,-dir.z)
			game.pitch=asin(dir.y)
			game.update_camera()
			var mouse:=InputEventMouseButton.new()
			mouse.button_index=MOUSE_BUTTON_LEFT
			mouse.pressed=true
			game._unhandled_input(mouse)
			check(relay.hits[i]==hit+1,"Pulse did not hit drone %d"%i)
			if i==0 and hit==1:
				check(game.load_game() and relay.hits[0]==2 and relay.stage==3,"Saved drone damage lost")
	check(relay.stage==4,"Archive did not survive both waves")
	game.hunter.position=World.DEPOT
	game.key(KEY_E)
	story_button(game,"Диспетчер")
	story_button(game,"Отдать оригинал")
	check(relay.stage==5 and relay.ending==2 and game.money==balance+1150,"Payroll ending failed")
	check(game.load_game() and relay.ending==2 and game.money==balance+1150,"Payout lost on resume")
	game.hunter.position=relay.YARD
	game.key(KEY_E)
	story_button(game,"Взяться за смену")
	check(relay.stage==3 and relay.drill and relay.hits.max()==0,"Optional repeat remained locked")
	relay.interrupt_shift(game)
	check(relay.stage==5 and relay.ending==2 and game.money==balance+1150,"Retry erased ending or paid twice")
	# Resolve the alternative branch from the same pre-payout progress.
	relay.restore({"stage":4})
	game.money=balance
	game.hunter.position=World.DEPOT
	game.key(KEY_E)
	story_button(game,"Диспетчер")
	story_button(game,"Передать запись")
	check(relay.ending==1 and game.money==balance+1350,"Radio ending failed")
	game.hunter.position=relay.YARD+Vector3(0,0,6.8)
	game.update_camera()
	relay.restore({"stage":3,"shield":1,"equipped":true})
	var at:=game.hands.position-Vector3.UP*0.41
	relay.drones[0].position=at+Vector3.RIGHT*0.60
	relay.pulse(game,relay.drones[0],at)
	relay.advance(game,0.07)
	check(relay.stage==2 and relay.bolts.is_empty(),"Hostile pulse or shield checkpoint failed")
	var blocked:=relay.collision(game,relay.YARD+Vector3(-5,0.65,-1),relay.YARD+Vector3(-9,0.65,-1))
	check(blocked.x>relay.YARD.x-8,"Lumber stack did not intercept fire")
	game.new_game()

func map_click(chart:Control, point:Vector2, button:int) -> void:
	for pressed in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=button
		click.position=point
		click.pressed=pressed
		chart._gui_input(click)

func test_navigation(game:Game) -> void:
	game.new_game()
	game.key(KEY_M)
	var chart:=game.hud.content.get_child(0).get_child(0) as CountyMap
	await process_frame
	await process_frame
	check(chart.project(World.Hills.circuit(0)).y>0 and chart.project(World.Hills.circuit(PI)).y<chart.MAP_SIZE.y,"Map does not frame the whole circuit")
	map_click(chart,chart.hotzones[3].get_center(),MOUSE_BUTTON_LEFT)
	check(game.waypoint==World.GAS,"Map label did not select the gas station")
	var cursor:=Vector2(146,101)
	var anchor:=chart.unproject(cursor)
	var initial_zoom:=chart.zoom
	map_click(chart,cursor,MOUSE_BUTTON_WHEEL_UP)
	check(chart.zoom>initial_zoom and chart.unproject(cursor).distance_to(anchor)<0.001,"Map zoom shifted cursor position")
	var held:=InputEventMouseButton.new()
	held.button_index=MOUSE_BUTTON_LEFT
	held.position=cursor
	held.pressed=true
	chart._gui_input(held)
	var motion:=InputEventMouseMotion.new()
	motion.position=cursor+Vector2(80,40)
	chart._gui_input(motion)
	held.pressed=false
	held.position=motion.position
	chart._gui_input(held)
	check(chart.unproject(motion.position).distance_to(anchor)<0.001 and game.waypoint==World.GAS,"Map drag dropped an extra marker")
	map_click(chart,cursor,MOUSE_BUTTON_RIGHT)
	check(not game.waypoint.is_finite(),"Map right click did not remove the marker")
	map_click(chart,cursor,MOUSE_BUTTON_LEFT)
	var mark:=game.waypoint
	check(mark.is_finite() and is_equal_approx(mark.y,World.Hills.height(mark)),"Off-road waypoint height incorrect")
	game.key(KEY_M)
	check(game.hud.mode.is_empty(),"M did not close the map")
	game.waypoint=Vector3.INF
	check(game.load_game() and game.waypoint.is_equal_approx(mark),"Waypoint did not survive load")
	game.job=0
	game.update_hud()
	check(game.hud.navigation.text.contains("Моя метка"),"Manual waypoint did not override the job arrow")
	game.hunter.position=mark
	game.update_hud()
	check(not game.waypoint.is_finite() and game.job==0 and game.hud.navigation.text.contains(game.current_step()[1]),"Waypoint arrival lost job navigation")
	game.new_game()

func test_ride(game:Game) -> void:
	var bike:=game.moped
	var distances:=[0.0,0.0]
	for wet in 2:
		bike.stop()
		bike.position=Vector3(1,0,320)
		bike.rotation=Vector3.ZERO
		bike.speed=12.0
		for i in 200:
			bike.ride(STEP,0,0,true,game.truck,float(wet))
			if i==12:
				check(bike.travel.x>0.018 and bike.brake_lens.emission_enabled,"Fork or stop lamp did not respond to braking")
			if is_zero_approx(bike.speed): break
		distances[wet]=320-bike.position.z
	print("Moped braking at 43.2 km/h, dry %.2f / slush %.2f m"%distances)
	check(distances[0]>5 and distances[1]>distances[0]*1.2,"Moped stopping distance does not depend on grip")
	bike.stop()
	bike.speed=8
	for i in 28:
		bike.ride(STEP,0,1,false,game.truck)
	check(bike.frame.rotation.z< -0.2 and bike.rotation.y<0 and not bike.brake_lens.emission_enabled,"Moped did not bank into the turn")
	for i in 60:
		bike.ride(STEP,0,0,false,game.truck)
	check(absf(bike.frame.rotation.z)<0.01,"Moped did not return upright")
	bike.stop()
	bike.position=Vector3(52,0,-347)
	bike.rotation=Vector3(0,-PI/2,0)
	for i in 60:
		bike.ride(STEP,0,0,true,game.truck)
	check(is_zero_approx(bike.speed),"Moped brake failed to hold on the ridge")
	for i in 60:
		bike.ride(STEP,0,0,false,game.truck)
	check(bike.speed< -0.45,"Moped did not roll downhill")
	var coast:=[0.0,0.0]
	for field in 2:
		bike.stop()
		bike.speed=10
		bike.rotation=Vector3.ZERO
		bike.position=Vector3(10 if field else 0,0,-94)
		for i in 50:
			bike.ride(STEP,0,0,false,game.truck)
			game.tracks.advance(bike,true)
		if not field:
			check(game.tracks.index==0,"Tyre prints appeared on the cleared road")
		coast[field]=bike.speed
	print("Moped coast from 10 m/s after 50 ticks, road %.2f / snow %.2f m/s"%coast)
	check(coast[0]>coast[1]+1 and coast[1]>3 and game.tracks.index>6,"Moped snow resistance or prints missing")
	game.tracks.reset()
	set_up_road_test(game,0,8)
	for i in 6:
		game.truck.position=Vector3(10,0,-94-i*0.45)
		game.tracks.advance(game.truck,false)
	check(game.tracks.index==10,"Rear axle did not leave two tracks")
	game.truck.position.z-=7.0
	game.tracks.advance(game.truck,false)
	check(game.tracks.index==10,"Tyre prints spanned teleport")
	game.new_game()
	check(game.tracks.multimesh.visible_instance_count==0,"New game retained tyre prints")
	set_up_road_test(game,0,8.1)
	game.drive_step(STEP,0,0,false)
	check(game.gear==2 and game.clutch<0.6,"Missing automatic clutch on upshift")
	game.truck.speed=7.8
	game.drive_step(STEP,0,0,false)
	check(game.gear==2,"Automatic gearbox hunted at upshift threshold")
	game.truck.speed=6.2
	game.drive_step(STEP,0,0,false)
	check(game.gear==1,"Automatic gearbox did not shift down")
	var wheels:=game.truck.suspension.wheel_load
	var forces:=game.truck.dynamics
	wheels[0]=1.4
	wheels[1]=0.6
	var inside:=forces.axle_limit(Vector3(4.3,0,350),Vector3.RIGHT*0.79,1,0.14,9.81,wheels,0)
	wheels[0]=0.6
	wheels[1]=1.4
	var outside:=forces.axle_limit(Vector3(4.3,0,350),Vector3.RIGHT*0.79,1,0.14,9.81,wheels,0)
	check(inside>outside+0.5,"Load split between cleared lane and slushy shoulder was ignored")
	game.truck.reset_suspension()

func test_loop_features(game:Game) -> void:
	game.new_game()
	var traffic:=game.world.traffic
	var truck:=game.truck
	var bike:=game.moped
	var mirrors:=truck.mirrors
	game.driving=true
	game.pitch=-0.065
	game.yaw=0
	truck.position=Vector3(2,0,-94)
	truck.rotation=Vector3.ZERO
	game.update_camera()
	check(mirrors.active[0] and mirrors.active[1],"Cab mirror or driver-side mirror out of view")
	game.yaw=-1.05
	game.update_camera()
	check(mirrors.active[2],"Passenger mirror not enabled on free look")
	for i in 3:
		check(mirrors.eyes[i].get_world_3d()==truck.get_world_3d() and not mirrors.eyes[i].get_cull_mask_value(mirrors.GLASS_LAYER),"Mirror did not share the world or recursively rendered itself")
		check(mirrors.eyes[i].global_basis.z.dot(truck.global_basis.z)< -0.8,"View does not look behind vehicle")
	var glass:=truck.screen
	glass.restore({"water":0.86})
	glass.advance(STEP,1,0)
	var parked_rate:=glass.flow
	glass.advance(STEP,1,24)
	check(glass.flow>2.5*parked_rate,"Moving air did not affect water flow")
	var flow:=glass.flow
	glass.restore(glass.snapshot())
	check(is_equal_approx(flow,glass.flow),"Water streaks jumped after restore")
	game.driving=false
	game.hunter.position=World.Hills.EAST_GAS-Vector3.RIGHT*1.65
	game.update_camera()
	for i in 3:
		check(not mirrors.active[i] and mirrors.views[i].render_target_update_mode==SubViewport.UPDATE_DISABLED,"Distant mirror still rendering")
	truck.position=World.Hills.EAST_GAS-Vector3.RIGHT*4
	game.interact()
	check(game.hud.mode=="station" and game.hud.title.text.contains("Восток") and game.refuel(5) and game.money==205,"Eastern fuel stop failed")
	game.hud.hide_menu()
	game.hunter.position=World.Hills.WEST_SERVICE+Vector3.BACK*1.8
	truck.position=World.Hills.WEST_SERVICE+Vector3.RIGHT*4
	game.wear=0.58
	game.interact()
	check(game.hud.mode=="service","Western service did not open")
	game.service(true)
	check(is_zero_approx(game.wear) and game.money==77 and game.hud.mode=="service","Western service payment or repair failed")
	game.hud.hide_menu()
	for car in traffic.cars: car.hide()
	for route in [4,5]:
		var circumference:=traffic.trip_length(route)
		var before:=traffic.point_on(route,circumference-0.1)
		check(before.distance_to(traffic.point_on(route,0.1))<0.205,"Traffic seam is not closed")
		traffic.routes[0]=route
		traffic.distances[0]=circumference-0.01
		traffic.speeds[0]=10
		traffic.place(0)
		traffic.cars[0].show()
		traffic.advance(STEP,truck,bike,game.hunter.position,true)
		check(traffic.distances[0]<0.3 and traffic.speeds[0]>9 and traffic.cars[0].position.distance_to(before)<0.4,"Traffic stopped at the ring seam")
		game.save_game()
		check(game.load_game() and traffic.routes[0]==route and traffic.cars[0].visible,"Orbit traffic missing from save")
		traffic.cars[0].hide()
	check(game.world.blocked(Vector3(1100,0,1100),0.3),"Map corners extend beyond circular boundary")
	for angle in 720:
		var point:=World.Hills.circuit(angle*TAU/720)
		check(World.Hills.asphalt(point) and absf(World.Hills.height(point))<0.001 and not game.world.blocked(point,4.9),"Ring obstructed near %s"%point)
	for x in range(-710,-5,4):
		var point:=Vector3(x,0,World.Hills.WEST_Z)
		check(World.Hills.asphalt(point) and not game.world.blocked(point,3.8),"West access blocked")
	for x in range(300,629,4):
		var point:=Vector3(x,0,World.ROAD_Z)
		check(World.Hills.dirt_lane(point) and not game.world.blocked(point,3.2),"Lake access blocked")
	game.new_game()
	for i in Workshop.PARTS.size(): game.shop.bolts[i]=Workshop.PARTS[i][2]
	game.shop.reservoirs.fill(100)
	truck.position=World.DEPOT
	check(game.accept(Game.JOBS.size()-1),"Ring delivery could not start")
	game.driving=true
	for i in 3:
		truck.position=game.destination()
		check(game.deliver(),"Ring delivery stage rejected")
	check(game.job<0 and game.money==1670 and not game.deliver(),"Ring payment missing or duplicated")
	game.new_game()

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.save_path = "user://playthrough-test.json"
	game.new_game()
	test_loop_features(game)
	await test_navigation(game)
	test_ride(game)
	game.new_game()
	await test_fields_and_reverse(game)
	game.new_game()
	check(game.money == 220 and not game.purchase(0), "Incorrect starting balance or purchase without funds")
	check(not game.ignition and game.moped.position.is_equal_approx(Game.Moped.START), "Moped missing at new game")
	game.hunter.position = game.moped.position + Vector3(0, 0, 0.9)
	game.key(KEY_F)
	check(game.riding and not game.driving, "Could not mount moped with pickup unbuilt")
	var bike_start := game.moped.position
	for i in 180:
		game.moped.ride(STEP, 1, 0, false, game.truck)
	game.key(KEY_F)
	check(game.riding and game.moped.position.distance_to(bike_start) > 10, "Moped did not move or allowed exit while moving")
	for i in 120:
		game.moped.ride(STEP, 0, 0, true, game.truck)
	game.save_game()
	var bike_parked := game.moped.position
	game.moped.reset()
	check(game.load_game() and game.riding and game.moped.position.is_equal_approx(bike_parked), "Moped position or mounted state was lost")
	game.key(KEY_F)
	check(not game.riding and game.can_walk(game.hunter.position), "No safe moped exit")
	game.hunter.position = World.GARAGE + Vector3(0, 0, 1.7)
	game.key(KEY_F)
	game.key(KEY_I)
	check(game.driving and not game.ignition and game.crank_left == 0, "Incomplete engine started")
	game.key(KEY_F)
	var garage := World.GARAGE
	var hood := game.truck.to_global(Vector3(0, 1.3, -1.67))
	game.hunter.position = garage + Vector3(2.5, 0, -2.95)
	use(game, game.shop.bench[1].global_position)
	check(game.shop.held == 1, "Could not pick up a part from the bench")
	game.hunter.position = garage + Vector3(-2.2, 0, 1.5)
	use(game, game.shop.fitted[1].global_position)
	check(game.shop.bolts[1] == -1, "Installed without required dependency")
	game.key(KEY_Q)
	var dropped: Vector3 = game.shop.bench[1].position
	check(game.shop.held == -1 and dropped.y < 0.2 and game.shop.bench[1].visible, "Q did not drop part on ground")
	game.save_game()
	game.shop.return_items()
	check(game.load_game() and game.shop.bench[1].position.is_equal_approx(dropped), "Ground item position did not survive load")
	use(game, game.shop.bench[1].global_position)
	check(game.shop.held == 1, "Could not pick up a part from the ground")
	game.shop.return_items()
	for i in Workshop.PARTS.size():
		if i == 3:
			continue
		var part: Vector3 = game.shop.bench[i].global_position
		game.hunter.position = Vector3(garage.x + 2.5, 0, part.z)
		use(game, part)
		check(game.shop.held == i, "Part aim did not select index %d" % i)
		if i == 2:
			var pistons := game.shop.bench[3].global_position
			game.hunter.position = Vector3(garage.x+2.5,0,pistons.z)
			use(game,pistons)
			check(game.shop.paired,"Piston pins did not join the bench set")
		game.hunter.position = garage + Vector3(-2.2, 0, 1.55)
		for cylinder in (4 if i==2 else 1):
			use(game,game.truck.to_global(game.shop.socket()))
			if i==2 and cylinder<3:
				check(game.shop.inserted==cylinder+1,"Piston failed to seat in its bore")
		check(game.shop.bolts[i] == 0, "Mount failed for %d" % i)
		game.hunter.position = garage + Vector3(2.5, 0, 3.32)
		use(game, game.shop.wrench.global_position)
		check(game.shop.held == -2, "Could not get wrench")
		game.hunter.position = garage + Vector3(-2.2, 0, 1.55)
		for bolt in Workshop.PARTS[i][2]:
			use(game, game.shop.bolt_point(i))
		check(game.shop.bolts[i] == Workshop.PARTS[i][2], "Bolt did not fasten for %d" % i)
		game.hunter.position = garage + Vector3(2.5, 0, 3.32)
		use(game, game.shop.wrench.global_position)
	for i in 3:
		var fluid: Vector3 = game.shop.fluids[i].global_position
		game.hunter.position = Vector3(garage.x + 2.5, 0, fluid.z)
		use(game, fluid)
		check(game.shop.held == -3 - i, "Could not pick up fluid %d" % i)
		game.hunter.position = garage + Vector3(-2.2, 0, 1.55)
		use(game, hood)
		check(is_equal_approx(game.fluid_level(i), 25) and is_equal_approx(game.shop.canisters[i], 75), "Liquid transfer did not conserve percentage")
		check(game.shop.held == -3 - i, "Canister was consumed by pouring")
		game.key(KEY_Q)
	check(game.shop.assembled() and is_equal_approx(game.fuel, 6), "Assembly or fluids incomplete")
	game.key(KEY_F)
	game.key(KEY_I)
	check(not game.ignition and game.crank_left > 0, "Starter stage was skipped")
	drive_for(game, 1.2, 0)
	check(game.ignition, "Assembled engine did not start")
	var sample := game.truck.motor.crank_sample(true)
	check(sample.data.size() == roundi(game.truck.motor.CRANK_TIME * sample.mix_rate) * 2, "Crank sample length differs from starter stage")
	drive_for(game, 4, 1)
	check(game.truck.position.x < 5 and game.truck.speed > 5, "Pickup could not leave garage")
	drive_for(game, 2, 0, 0, true)
	game.truck.position = World.DEPOT + Vector3(0, 0, 5)
	game.truck.rotation.y = 0
	game.key(KEY_F)
	game.hunter.position = World.DEPOT + Vector3(1.7, 0, 0)
	game.interact()
	check(game.hud.mode == "depot", "Could not open depot")
	check(game.accept(0), "Could not accept delivery")
	game.hud.hide_menu()
	check(game.truck.cargo.visible, "Cargo failed to load")
	check(not game.deliver() and game.money == 220, "Paid out away from destination")
	game.truck.position = Vector3(0, 0, -49)
	game.hunter.position = Vector3(1.7, 0, -49)
	game.key(KEY_F)
	check(game.driving, "Cannot enter cabin at depot")
	drive_for(game, 14, 1)
	check(game.truck.position.z < -245, "Could not drive the delivery route")
	drive_for(game, 4, 0, 0, true)
	game.truck.position = World.STOPS[0]
	game.interact()
	check(game.money == 660 and game.completed == 1 and game.job == -1 and not game.truck.cargo.visible, "Delivery reward or cleanup failed")
	game.truck.position = World.SHOP + Vector3(0, 0, 5)
	game.key(KEY_F)
	game.hunter.position = World.SHOP + Vector3(1.7, 0, 0)
	game.interact()
	check(game.hud.mode == "shop", "Could not open shop")
	check(game.purchase(0) and game.money == 40 and not game.purchase(0), "Purchase could not debit exactly once")
	check(not game.fit(0), "Upgrade could be installed at store")
	game.hud.hide_menu()
	game.truck.position = Vector3(0, 0, 0)
	game.truck.rotation.y = 0
	game.truck.speed = 0
	drive_for(game, 1, 1)
	var stock_speed: float = game.truck.speed
	game.recover()
	game.hunter.position = game.shop.bench_marker.slide(Vector3.UP) + Vector3(0, 0, -1.6)
	use(game, game.shop.bench_marker)
	check(game.hud.mode == "upgrade", "Could not open upgrade bench")
	check(game.fit(0), "Upgrade refused at the garage")
	game.hud.hide_menu()
	game.truck.position = Vector3(0, 0, 0)
	game.truck.rotation.y = 0
	game.truck.speed = 0
	game.driving = true
	game.start_engine()
	drive_for(game, 1.2, 0)
	drive_for(game, 1, 1)
	check(game.truck.speed > stock_speed * 1.27, "Installed intake did not improve acceleration")
	game.menu("map")
	await process_frame
	game.save_game()
	var location: Vector3 = game.truck.position
	var fuel: float = game.fuel
	game.money = 0
	game.shop.bolts.fill(-1)
	game.installed.fill(false)
	game.truck.position = Vector3.ZERO
	check(game.load_game(), "Saved data could not be loaded")
	check(game.money == 40 and game.installed[0] and game.shop.assembled() and game.completed == 1, "Save lost gameplay progress")
	check(game.truck.position.is_equal_approx(location) and is_equal_approx(game.fuel, fuel), "Save lost pickup position or fuel")
	check(game.shop.canisters == [75.0, 75.0, 75.0] and game.shop.reservoirs == [25.0, 25.0], "Liquid percentages did not survive load")
	await test_update(game)
	await test_county(game)
	test_glass(game)
	test_district(game)
	var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path))
	previous["version"] = 4
	previous["installed"] = [true,false,false,false,false,false]
	previous["owned"] = previous.installed
	previous.erase("traffic")
	previous.erase("traffic_speeds")
	var old_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	old_file.store_string(JSON.stringify(previous))
	old_file.close()
	check(game.load_game() and game.installed.size() == game.shop.UPGRADES.size() and game.shop.tuning.kits[0].visible and not game.shop.tuning.kits[8].visible, "0.5 save failed to migrate installed kits")
	var legacy := FileAccess.open(game.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 1, "fuel": 18, "liquid": [true, false, true]}))
	legacy.close()
	check(game.load_game() and game.shop.reservoirs == [100.0, 0.0] and game.shop.canisters == [100.0, 100.0, 100.0] and game.fuel == 18, "Legacy save migration failed")
	game.driving = false
	game.riding = false
	game.shop.held = -1
	game.hunter.position = World.SHOP
	game.update_camera()
	game.interact()
	check(game.hud.mode == "shop", "Store interaction failed")
	var cash := game.money
	game.buy_supply(true)
	game.buy_supply(false)
	check(game.money == cash-17 and game.life.beers == 1 and game.life.cigarettes == 10,"Supply purchase failed")
	game.menu("inventory")
	game.use_supply("beer")
	check(game.life.beers == 0 and game.life.bottle.visible and game.life.bladder > 50,"Drinking failed")
	game.life.advance(3,World.SHOP,0,false)
	game.use_supply("smoke")
	check(game.life.cigarette.visible and game.life.cigarettes == 9,"Smoking failed")
	game.life.advance(8,World.SHOP,0,false)
	var bladder := game.life.bladder
	game.life.advance(1,World.SHOP,0,true)
	check(game.life.stream.visible and game.life.bladder < bladder,"Urination failed")
	game.save_game()
	game.life.cigarettes = 0
	check(game.load_game() and game.life.cigarettes == 9,"Supplies were lost on load")
	for i in 3:
		var resident := game.residents.people[i].position
		game.hunter.position = resident+Vector3(0,0,1.35)
		use(game,resident+Vector3.UP*1.3)
		check(game.hud.message.text.contains(game.residents.NAMES[i]),"Resident conversation did not trigger")
	var music_path := ProjectSettings.globalize_path("user://test-music")
	DirAccess.make_dir_recursive_absolute(music_path)
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(4096)
	clip.data = pcm
	clip.save_to_wav(music_path.path_join("sample.wav"))
	game.radio.folder = music_path
	game.radio.rescan()
	check(game.radio.tracks.size() == 1 and game.radio.playing,"External WAV did not start")
	game.radio.stop()
	DirAccess.remove_absolute(music_path.path_join("sample.wav"))
	DirAccess.remove_absolute(music_path)
	test_drivetrain_and_store(game)
	test_local_traffic_and_ground(game)
	test_wet_handling(game)
	test_taxi_shift_and_privacy(game)
	await test_relay_job(game)
	test_first_start_guide(game)
	await test_weather_camera_story(game)
	# Allow playback requests issued in the same simulated frame to reach the audio mixer.
	await create_timer(0.65).timeout
	DirAccess.remove_absolute(game.save_path)
	game.queue_free()
	await process_frame
	# Let the audio mixer release the last collision playback before shutting down the test process.
	await create_timer(0.20).timeout
	print("PLAYTHROUGH: ", "PASS" if failures == 0 else "%d failures" % failures)
	quit(0 if failures == 0 else 1)
