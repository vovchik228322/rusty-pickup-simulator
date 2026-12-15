extends Node3D

const Hills:=preload("res://highlands.gd")
const Shape := preload("res://vehicle_shape.gd")
const RADIUS := 2.45
const SOUTH := 67.0
const NORTH := -504.0
const STRAIGHT := SOUTH-NORTH
const TURN := PI*RADIUS
const LAP := 2*(STRAIGHT+TURN)
const STARTS := [37.0,235.0,451.0,650.0,829.0,1032.0]
const BREAKDOWN := Vector3(-8,0,-309)
var world
var cars: Array[Node3D] = []
var distances: Array[float] = []
var speeds: Array[float] = []
var tyres: Array = []
var rescue_motor := preload("res://motor_audio.gd").new()
var stranded: Node3D
var recently_repaired := false
var hazard := Node3D.new()
var flash_time := 0.0

func rider(parent: Node3D, at: Vector3, jacket: Color, seated: bool) -> Node3D:
	var actor := Node3D.new()
	parent.add_child(actor)
	actor.position = at
	var skin := Color("#ba8d70")
	world.cylinder(actor,Vector3(0,0.25,0),0.17,0.22,0.42,jacket,10)
	world.cylinder(actor,Vector3(0,0.57,-0.01),0.116,0.12,0.24,skin,12)
	world.cylinder(actor,Vector3(0,0.69,0),0.131,0.115,0.085,Color("#4d4136"),12)
	world.box(actor,Vector3(0,0.56,-0.124),Vector3(0.043,0.04,0.032),skin)
	for side in [-1,1]:
		world.box(actor,Vector3(side*0.047,0.604,-0.119),Vector3(0.024,0.014,0.012),Color("#423c36"))
		var arm: MeshInstance3D = world.box(actor,Vector3(side*0.205,0.23,-0.055),Vector3(0.095,0.29,0.12),jacket)
		arm.rotation.x = 0.53 if seated else 0
		world.box(actor,Vector3(side*0.205,0.14,-0.19 if seated else -0.055),Vector3(0.09,0.09,0.23 if seated else 0.10),skin)
		var leg_at := Vector3(side*0.091,-0.04,-0.14) if seated else Vector3(side*0.091,-0.37,0)
		world.box(actor,leg_at,Vector3(0.15,0.14 if seated else 0.79,0.39 if seated else 0.18),Color("#394447"))
		if not seated:
			world.box(actor,Vector3(side*0.091,-0.76,-0.034),Vector3(0.15,0.11,0.25),Color("#483e34"))
	preload("res://mesh_batches.gd").pack(actor)
	return actor

func vehicle(tone: Color, wagon: bool) -> Node3D:
	var car:Node3D=(preload("res://assets/vehicles/alder.glb") if wagon else preload("res://assets/vehicles/meridian.glb")).instantiate()
	add_child(car)
	var body:MeshInstance3D=car.get_node("Coachwork")
	for i in body.mesh.get_surface_count():
		var base:StandardMaterial3D=body.mesh.surface_get_material(i)
		if base.resource_name.begins_with("County glazing"):
			body.set_surface_override_material(i,world.surfaces.glass(false))
		elif "enamel" in base.resource_name and base.resource_name!="Wheel enamel":
			var paint:StandardMaterial3D=base.duplicate()
			paint.albedo_color=tone
			body.set_surface_override_material(i,paint)
	rider(car,Vector3(-0.37,0.87,-0.13),Color("#637b83"),true)
	var wheels: Array[Node3D]=[]
	for name in ["FrontL","FrontR","RearL","RearR"]:
		var hub:MeshInstance3D=car.get_node(name)
		world.surfaces.dress_tyre(hub,0.353)
		wheels.append(hub)
	car.set_meta("wheels",wheels)
	return car

func work_pickup(color: Color) -> Node3D:
	var car: Node3D = preload("res://assets/vehicles/fieldline.glb").instantiate()
	add_child(car)
	for panel in car.get_children():
		if panel is MeshInstance3D:
			for i in panel.mesh.get_surface_count():
				if panel.mesh.surface_get_material(i).resource_name == "Truck enamel":
					var enamel: ShaderMaterial = world.surfaces.paint(color).duplicate()
					enamel.set_shader_parameter("panel_offset",panel.position)
					panel.set_surface_override_material(i,enamel)
				elif panel.mesh.surface_get_material(i).resource_name == "Pale windscreen":
					panel.set_surface_override_material(i,world.surfaces.glass(false))
	rider(car,Vector3(-0.42,0.98,0.14),Color("#855c49"),true)
	for wheel in ["FrontL","FrontR","RearL","RearR"]:
		world.surfaces.dress_tyre(car.get_node(wheel),0.425)
	car.set_meta("half_length",2.50)
	car.set_meta("wheels",[car.get_node("FrontL"),car.get_node("FrontR"),car.get_node("RearL"),car.get_node("RearR")])
	return car

# A shared pair of emissive materials makes the lamp faces readable in fog.
# Only nearby cars cast a headlight on the road.
var lamp_glass:=StandardMaterial3D.new()
var rear_glass:=StandardMaterial3D.new()
var beams:Array[SpotLight3D]=[]
var beam_strength:=0.0

func fit_lights(car:Node3D,index:int) -> void:
	var nose:float=[-2.27,-2.27,-2.48,-2.44,-2.44,-1.91][index]
	var tail:float=[2.18,2.27,2.46,2.49,2.49,1.79][index]
	var front_y:float=[0.768,0.77,1.04,0.90,0.90,0.90][index]
	var front_x:float=[0.701,0.624,0.735,0.68,0.68,0.68][index]
	for side in [-1,1]:
		var lens:MeshInstance3D
		if index==0:
			lens=world.cylinder(car,Vector3(side*front_x,front_y,nose),0.065,0.065,0.008,Color.WHITE,24)
			lens.rotation.x=PI/2
		else:
			lens=world.box(car,Vector3(side*front_x,front_y,nose),Vector3(0.18,0.096,0.009),Color.WHITE)
		lens.material_override=lamp_glass
		world.box(car,Vector3(side*(0.65 if index<2 else 0.76),0.785 if index<2 else 0.74,tail),Vector3(0.15,0.077,0.009),Color.WHITE).material_override=rear_glass
	var beam:=SpotLight3D.new()
	car.add_child(beam)
	beam.position=Vector3(0,front_y,nose-0.09)
	beam.rotation.x=-0.12
	beam.spot_range=36
	beam.spot_angle=30
	beam.light_color=Color("#ffe6b4")
	beam.hide()
	beams.append(beam)
	if index<2:
		var plate:Label3D=world.placard(car,Vector3(0,0.60,nose-0.073),"К 047 СК" if index==0 else "А 318 СК",0.00092,PI)
		plate.outline_size=0
		plate.modulate=Color("#263334")

func daylight(value:float,cloud:float) -> void:
	beam_strength=1.0-smoothstep(0.22,0.60,value-0.20*cloud)
	lamp_glass.emission_energy_multiplier=beam_strength*2.7
	rear_glass.emission_energy_multiplier=0.15+beam_strength*1.6
	for beam in beams: beam.light_energy=beam_strength*2.4

func build(map) -> void:
	world = map
	lamp_glass.albedo_color=Color("#e5dbb6")
	lamp_glass.emission_enabled=true
	lamp_glass.emission=Color("#ffe3a3")
	rear_glass.albedo_color=Color("#982c28")
	rear_glass.emission_enabled=true
	rear_glass.emission=Color("#ee4230")
	var colors := ["#687f8c","#a36e48","#768165","#b9aa89","#804d46","#637c76"]
	var styles := ["Седан","Универсал","Пикап","Почтовый фургон","Бортовой грузовик","Вездеход"]
	for i in STARTS.size():
		var car: Node3D
		if i<2:
			car=vehicle(Color(colors[i]),i==1)
		elif i==2:
			car=work_pickup(Color(colors[i]))
			car.set_meta("wheel_radius",0.425)
		else:
			car=preload("res://fleet.gd").utility(self,styles[i],Color(colors[i]))
		fit_lights(car,i)
		if i>=3: preload("res://mesh_batches.gd").pack(car,car.get_meta("wheels"))
		car.set_meta("model",styles[i])
		cars.append(car)
		tyres.append(car.get_meta("wheels"))
		routes.append(i%2)
		distances.append(projected(i%2,Vector3(0,0,30-i*42)))
		speeds.append(10.0)
		place(i)
	stranded = vehicle(Color("#a57d4a"),true)
	stranded.position = BREAKDOWN
	stranded.hide()
	stranded.add_child(rescue_motor)
	rescue_motor.build(4)
	stranded.add_child(hazard)
	for side in [-1,1]:
		for z in [-2.10,2.07]:
			world.box(hazard,Vector3(side*0.82,0.75,z),Vector3(0.105,0.10,0.10),Color("#ffb241"))
	var pack: MeshInstance3D = world.box(stranded,Vector3(0.42,1.04,-1.6),Vector3(0.32,0.19,0.19),Color("#b45c40"))
	for i in 2:
		var lead: MeshInstance3D = world.box(pack,Vector3(-0.21,0.10,0.04-i*0.11),Vector3(0.34,0.026,0.027),Color("#353532") if i else Color("#bc483a"))
		lead.rotation.z = -0.19

# A trip runs once between road endpoints. Empty slots are reused outside the camera view.
const SPAN := 1090.0
const SIDE_SPAN := 272.0
var routes: Array[int]=[]
var spawn_in:=0.0
var cursor:=0

func trip_length(route:int) -> float:
	if route>=4: return TAU*lane_radius(route)
	return SPAN if route<2 else SIDE_SPAN

func lane_radius(route:int) -> float:
	# The right lane is inside the curve when travelling clockwise.
	return Hills.RING+(-RADIUS if route==4 else RADIUS)

func point_on(route:int, distance:float) -> Vector3:
	if route>=4:
		var angle:=distance/lane_radius(route)
		return Hills.circuit(angle if route==4 else -angle,lane_radius(route)-Hills.RING)
	var d:=clampf(distance,0,trip_length(route))
	var shoulder:=smoothstep(trip_length(route)-20.0,trip_length(route)-2.0,d)*3.9
	match route:
		0: return Vector3(RADIUS+shoulder,0,500.0-d)
		1: return Vector3(-RADIUS-shoulder,0,-590.0+d)
		2: return Vector3(12.0+d,0,world.ROAD_Z+1.55+shoulder)
		_: return Vector3(284.0-d,0,world.ROAD_Z-1.55-shoulder)

func projected(route:int, at:Vector3) -> float:
	if route>=4:
		var angle:=atan2(at.x,-at.z)
		return fposmod(angle if route==4 else -angle,TAU)*lane_radius(route)
	match route:
		0: return 500-at.z
		1: return at.z+590
		2: return at.x-12
		_: return 284-at.x

func restore(saved:Array, saved_speeds:Array, truck:Node3D, bike:Node3D, foot:Vector3, trips:Array=[]) -> void:
	recently_repaired=false
	spawn_in=0
	cursor=0
	for i in cars.size():
		var route:=i%2
		var distance:=projected(route,foot)+([25.0,66.0,-54.0,-93.0,116.0,-138.0][i] as float)
		var active:=distance>0 and distance<SPAN and absf(foot.x)<175
		if i<saved.size() and i<trips.size():
			route=clampi(int(trips[i]),0,5)
			active=int(trips[i])>=0
			distance=float(saved[i])
		elif i<saved.size():
			# Pre-0.13 saves used distance around a closed highway circuit.
			var old:=fposmod(float(saved[i]),LAP)
			route=0 if old<STRAIGHT+TURN else 1
			var z:=SOUTH-minf(old,STRAIGHT) if route==0 else NORTH+minf(old-STRAIGHT-TURN,STRAIGHT)
			distance=projected(route,Vector3(0,0,z))
		routes[i]=route
		distances[i]=clampf(distance,0,trip_length(route))
		speeds[i]=clampf(float(saved_speeds[i]),0,13) if i<saved_speeds.size() else 9.0
		place(i)
		if saved.is_empty():
			active=active and not occupies(cars[i],truck.position,3.0) and not occupies(cars[i],bike.position,2.0) and not occupies(cars[i],foot,1.0)
		cars[i].visible=active

func trip_snapshot() -> Array:
	var result: Array=[]
	for i in cars.size():
		result.append(routes[i] if cars[i].visible else -1)
	return result

func place(i:int) -> void:
	var route:=routes[i]
	var p:=point_on(route,distances[i])
	p.y=world.Hills.height(p)
	cars[i].position=p
	var tangent:=(point_on(route,distances[i]+0.12)-point_on(route,distances[i]-0.12)).normalized()
	cars[i].rotation=Vector3(0,atan2(-tangent.x,-tangent.z),0)
	if route>=2:
		cars[i].rotation.x=atan(world.Hills.grade(p,-cars[i].basis.z))

func populate(dt:float,focus:Vector3,camera:Camera3D,truck:Node3D,bike:Node3D) -> void:
	spawn_in-=dt
	if spawn_in>0:
		return
	spawn_in=0.65
	for i in cars.size():
		var car:=cars[i]
		var far:=car.position.distance_to(focus)
		beams[i].visible=car.visible and beam_strength>0.04 and far<90.0
		var arrived:=distances[i]>=trip_length(routes[i])
		if car.visible and (far>235 or arrived and far>35 and not camera.is_position_in_frustum(car.position)):
			car.hide()
	for i in cars.size():
		if cars[i].visible:
			continue
		cursor+=1
		for attempt in 24:
			var route:=(cursor+attempt)%6
			var offset:=54.0+fposmod(cursor*17.0+attempt*13.0,77.0)
			var d:=projected(route,focus)+offset*(1 if (attempt/6+cursor)%2 else -1)
			if route>=4:
				d=fposmod(d,trip_length(route))
			elif d<6 or d>trip_length(route)-12:
				continue
			var at:=point_on(route,d)
			at.y=world.Hills.height(at)
			if at.distance_to(focus)>157 or at.distance_to(truck.position)<16 or at.distance_to(bike.position)<9:
				continue
			if camera.is_position_in_frustum(at+Vector3.UP) or (at-focus).length()<41:
				continue
			var clear:=true
			for other in cars:
				if other.visible and other.position.distance_to(at)<24:
					clear=false
					break
			if not clear:
				continue
			routes[i]=route
			distances[i]=d
			speeds[i]=7 if route in [2,3] else 10
			place(i)
			cars[i].reset_physics_interpolation()
			cars[i].show()
			return

func occupies(car: Node3D, at: Vector3, padding: float) -> bool:
	var local := car.to_local(at)
	return absf(local.x) < 1.0+padding and absf(local.z) < float(car.get_meta("half_length",2.12))+padding

func contact_at(at: Vector3, radius: float) -> Dictionary:
	for i in range(-1,cars.size()):
		var car := stranded if i<0 else cars[i]
		if not car or not car.visible or not occupies(car,at,radius):
			continue
		var half_length := float(car.get_meta("half_length",2.12))
		var local := car.to_local(at)
		var normal: Vector3 = world.footprint_normal(Vector2(local.x,local.z),Rect2(-1,-half_length,2,2*half_length))
		return {"normal":normal.rotated(Vector3.UP,car.rotation.y),"velocity":Vector3.ZERO if i<0 else -car.transform.basis.z*speeds[i]}
	return {}

func blocked(at: Vector3, radius: float) -> bool:
	for car in cars:
		if car.visible and occupies(car,at,radius):
			return true
	return stranded.visible and occupies(stranded,at,radius)

func advance(dt: float, truck: Node3D, bike: Node3D, foot: Vector3, walking: bool) -> void:
	if stranded.visible:
		flash_time += dt
		hazard.visible = not recently_repaired and fmod(flash_time,1.0) < 0.5
		if recently_repaired and stranded.position.distance_to(foot if walking else truck.position) > 85 and stranded.position.distance_to(bike.position) > 85:
			stranded.hide()
			recently_repaired = false
	for i in cars.size():
		if not cars[i].visible:
			continue
		var route:=routes[i]
		var target := (7.5 if route in [2,3] else 11.0)+i%3
		for other in cars.size():
			if other==i or not cars[other].visible or routes[other]!=route: continue
			var gap:=distances[other]-distances[i]
			if route>=4: gap=fposmod(gap,trip_length(route))
			if gap>0 and gap<12: target=0
		# Only cars within reach of the 12 m probe can possibly hit the
		# player. Use the horizontal distance to stay conservative on hills.
		var at:=cars[i].position.slide(Vector3.UP)
		var close:=(at.distance_squared_to(truck.position.slide(Vector3.UP))<17*17
			or at.distance_squared_to(bike.position.slide(Vector3.UP))<16*16
			or (walking and at.distance_squared_to(foot.slide(Vector3.UP))<15*15))
		for offset in [2.4,4.0,6.0,8.0,10.0,12.0] if close else []:
			var point := point_on(route,distances[i]+float(offset))
			point.y=cars[i].position.y
			var pickup := truck.to_local(point)
			var moped := bike.to_local(point)
			if (absf(pickup.x)<2.06 and absf(pickup.z)<3.47) or (absf(moped.x)<1.50 and absf(moped.z)<2.0) or (walking and point.distance_to(foot)<1.55):
				target = 0
				if float(offset) <= 4.0:
					speeds[i] = 0
				break
		speeds[i] = move_toward(speeds[i],target,dt*(12.0 if target==0 else 2.8))
		distances[i]+=speeds[i]*dt
		if route>=4:
			distances[i]=fposmod(distances[i],trip_length(route))
		elif distances[i]>=trip_length(route):
			distances[i]=trip_length(route)
			speeds[i]=0
			place(i)
			continue
		place(i)
		for wheel: Node3D in tyres[i]:
			wheel.rotate_x(-speeds[i]*dt/float(cars[i].get_meta("wheel_radius",0.35)))
