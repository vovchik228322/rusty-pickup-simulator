extends Node3D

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
	return actor

func vehicle(tone: Color, wagon: bool) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	var paint: Material = world.material(tone)
	var metal := Color("#b0b4a9")
	Shape.shell(car,[Vector4(-2.10,0.66,1.48,0.35),Vector4(-1.86,0.72,1.81,0.54),Vector4(-0.74,0.76,1.84,0.58),Vector4(1.63,0.75,1.82,0.58),Vector4(2.07,0.72,1.65,0.46)],0.26,paint)
	var rear := 1.69 if wagon else 0.96
	Shape.shell(car,[Vector4(-0.53,1.59,1.37,0.07), Vector4(-0.39,1.62,1.46,0.11),Vector4(rear-0.12,1.62,1.49,0.11),Vector4(rear,1.58,1.44,0.07)],0.35,paint)
	for sx in [-1,1]:
		for z in [-0.73,0.35,rear]:
			var post: MeshInstance3D = world.box(car,Vector3(sx*0.72,1.29,z),Vector3(0.066,0.62,0.083),tone)
			if z < 0:
				post.rotation.x = 0.64
		world.box(car,Vector3(sx*0.9,0.84,0.38),Vector3(0.033,0.051,2.85),metal)
		for z in [-0.08,0.78]:
			world.box(car,Vector3(sx*0.928,0.955,z),Vector3(0.025,0.03,0.14),Color("#363d39"))
		world.box(car,Vector3(sx*0.67,0.78,-2.066),Vector3(0.32,0.16,0.09),Color("#f9e3b2"))
		world.box(car,Vector3(sx*0.68,0.79,2.044),Vector3(0.25,0.14,0.08),Color("#9a352d"))
	var glass: ShaderMaterial = world.surfaces.glass(true)
	var wind: MeshInstance3D = world.box(car,Vector3(0,1.29,-0.73),Vector3(1.40,0.67,0.024),Color.WHITE)
	wind.rotation.x = 0.64
	wind.material_override = glass
	var rear_window: MeshInstance3D = world.box(car,Vector3(0,1.30,rear),Vector3(1.40,0.53,0.024),Color.WHITE)
	rear_window.material_override = glass
	for side in [-1,1]:
		var side_glass: MeshInstance3D = world.box(car,Vector3(side*0.72,1.30,(rear-0.44)/2),Vector3(0.018,0.51,rear+0.44),Color.WHITE)
		side_glass.material_override = glass
		world.box(car,Vector3(side*0.77,1.038,(rear-0.63)/2),Vector3(0.07,0.037,rear+0.63),metal)
		world.box(car,Vector3(side*0.91,0.58,0.05),Vector3(0.045,0.06,2.25),Color("#404647"))
		world.box(car,Vector3(side*0.83,1.10,-0.56),Vector3(0.19,0.04,0.053),metal)
		world.box(car,Vector3(side*0.96,1.14,-0.58),Vector3(0.19,0.10,0.12),tone)
		world.box(car,Vector3(side*0.89,0.90,-1.7),Vector3(0.033,0.057,0.14),Color("#bd783c"))
		world.box(car,Vector3(side*0.902,0.786,0.30),Vector3(0.013,0.35,0.016),tone.darkened(0.43))
		world.box(car,Vector3(side*0.67,0.78,-2.12),Vector3(0.25,0.12,0.015),Color("#fff0c8"))
	world.box(car,Vector3(0,0.63,2.099),Vector3(1.72,0.10,0.10),metal)
	world.box(car,Vector3(0,0.984,-0.61),Vector3(1.44,0.13,0.22),Color("#444c49"))
	var steering := Shape.hoop(car,0.135,0.158,0.028,world.material(Color("#353b37")))
	steering.rotation = Vector3(1.04,0,0)
	steering.position = Vector3(-0.39,1.14,-0.34)
	world.box(car,Vector3(0,0.63,-2.11),Vector3(1.75,0.094,0.095),metal)
	world.box(car,Vector3(0,0.79,-2.10),Vector3(0.72,0.13,0.042),Color("#363d39"))
	for i in 4:
		world.box(car,Vector3(0,0.735+i*0.035,-2.125),Vector3(0.70,0.012,0.012),metal)
	var plate: Label3D = world.placard(car,Vector3(0,0.588,-2.17),"СОСНА",0.0015,PI)
	plate.outline_size = 1
	for x in [-0.39,0.39]:
		world.box(car,Vector3(x,1.09,0.20),Vector3(0.44,0.43,0.12),Color("#514b42"))
	rider(car,Vector3(-0.39,0.87,0),Color("#637b83"),true)
	var wheels: Array[Node3D] = []
	for side in [-1,1]:
		for z in [-1.33,1.33]:
			var hub := Node3D.new()
			car.add_child(hub)
			hub.position = Vector3(side*0.86,0.36,z)
			world.cylinder(hub,Vector3.ZERO,0.35,0.35,0.19,Color("#272c2a"),20).rotation.z = PI/2
			world.cylinder(hub,Vector3(side*0.103,0,0),0.19,0.19,0.025,metal,12).rotation.z = PI/2
			for i in 5:
				var a := i*TAU/5.0
				world.cylinder(hub,Vector3(side*0.121,0.11*cos(a),0.11*sin(a)),0.022,0.022,0.008,Color("#48514e"),8).rotation.z = PI/2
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

func build(map) -> void:
	world = map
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
		car.set_meta("model",styles[i])
		cars.append(car)
		tyres.append(car.get_meta("wheels"))
		distances.append(STARTS[i])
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

func restore(saved: Array, saved_speeds: Array, truck: Node3D, bike: Node3D, foot: Vector3) -> void:
	recently_repaired = false
	for i in cars.size():
		distances[i] = fposmod(float(saved[i]),LAP) if i < saved.size() else STARTS[i]
		speeds[i] = clampf(float(saved_speeds[i]),0,13) if i < saved_speeds.size() else 10.0
		place(i)
		if saved.is_empty():
			while occupies(cars[i],truck.position,2.5) or occupies(cars[i],bike.position,1.2) or occupies(cars[i],foot,0.4):
				distances[i] = fposmod(distances[i]+9,LAP)
				place(i)

func path_at(distance: float) -> Vector3:
	var d := fposmod(distance,LAP)
	if d < STRAIGHT:
		return Vector3(RADIUS,0,SOUTH-d)
	d -= STRAIGHT
	if d < TURN:
		return Vector3(RADIUS*cos(d/RADIUS),0,NORTH-RADIUS*sin(d/RADIUS))
	d -= TURN
	if d < STRAIGHT:
		return Vector3(-RADIUS,0,NORTH+d)
	var angle := (d-STRAIGHT)/RADIUS
	return Vector3(-RADIUS*cos(angle),0,SOUTH+RADIUS*sin(angle))

func place(i: int) -> void:
	var car := cars[i]
	car.position = path_at(distances[i])
	var forward := path_at(distances[i]+0.05)-car.position
	car.rotation.y = atan2(-forward.x,-forward.z)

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
		if occupies(car,at,radius):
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
		var target := 11.0 + i%3
		var phase := fposmod(distances[i],STRAIGHT+TURN)
		if phase > STRAIGHT-10:
			target = 3.2
		for other in cars.size():
			if other != i and fposmod(distances[other]-distances[i],LAP) < 12:
				target = 0
		# Sample the centre of the lane ahead, including the return bends.
		for offset in [2.4,4.0,6.0,8.0,10.0,12.0]:
			var point := path_at(distances[i]+float(offset))
			var pickup := truck.to_local(point)
			var moped := bike.to_local(point)
			if (absf(pickup.x)<2.06 and absf(pickup.z)<3.47) or (absf(moped.x)<1.50 and absf(moped.z)<2.0) or (walking and point.distance_to(foot)<1.55):
				target = 0
				if float(offset) <= 4.0:
					speeds[i] = 0
				break
		speeds[i] = move_toward(speeds[i],target,dt*(12.0 if target==0 else 2.8))
		distances[i] = fposmod(distances[i]+speeds[i]*dt,LAP)
		place(i)
		for wheel: Node3D in tyres[i]:
			wheel.rotate_x(-speeds[i]*dt/float(cars[i].get_meta("wheel_radius",0.35)))
