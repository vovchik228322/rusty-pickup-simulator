extends RefCounted

const Shape := preload("res://vehicle_shape.gd")

# The utility chassis has a separate cab, leaving room for three distinct rear bodies.
static func utility(traffic, style: String, tone: Color) -> Node3D:
	var map = traffic.world
	var car := Node3D.new()
	traffic.add_child(car)
	var four_by_four := style == "Вездеход"
	var axle := 1.14 if four_by_four else 1.58
	var nose := -1.84 if four_by_four else -2.37
	var tail := 1.75 if four_by_four else 2.45
	var rubber := Color("#272c2a")
	var steel := Color("#565c57")
	var trim := Color("#b4b6a8")
	var radius := 0.41 if four_by_four else 0.38
	car.set_meta("half_length",maxf(-nose,tail)+0.13)
	Shape.shell(car,[Vector4(nose,0.84,1.58,0.43),Vector4(nose+0.16,0.86,1.78,0.53),Vector4(-0.77,0.89,1.83,0.60),Vector4(0.31,0.86,1.83,0.55)],0.31,map.material(tone))
	map.box(car,Vector3(0,0.51,(nose+tail)/2),Vector3(1.34,0.20,tail-nose),steel)
	Shape.shell(car,[Vector4(-0.88,1.89,1.59,0.10),Vector4(-0.72,1.94,1.77,0.14),Vector4(0.26,1.94,1.77,0.14),Vector4(0.40,1.89,1.64,0.10)],0.35,map.material(tone))
	map.box(car,Vector3(0,1.19,-0.71),Vector3(1.50,0.13,0.35),rubber)
	map.box(car,Vector3(0,1.01,0),Vector3(1.50,0.15,0.44),Color("#776556"))
	var rim := Shape.hoop(car,0.112,0.14,0.022,map.material(rubber))
	rim.position=Vector3(-0.41,1.32,-0.58)
	rim.rotation=Vector3(1.1,0,0)
	map.box(car,Vector3(0,0.84,nose-0.012),Vector3(0.96,0.32,0.038),rubber)
	map.box(car,Vector3(0,1.57,0.34),Vector3(1.72,0.62,0.07),tone)
	var glass: Material = map.surfaces.glass(true)
	var front: MeshInstance3D = map.box(car,Vector3(0,1.51,-0.87),Vector3(1.60,0.77,0.028),Color.WHITE)
	front.rotation.x=0.16
	front.material_override=glass
	for side in [-1,1]:
		for z in [-0.85,0.32]:
			var pillar: MeshInstance3D = map.box(car,Vector3(side*0.83,1.52,z),Vector3(0.085,0.79,0.085),tone)
			if z<0:
				pillar.rotation.x=0.16
		map.box(car,Vector3(side*0.844,1.52,-0.23),Vector3(0.024,0.62,1.0),Color.WHITE).material_override=glass
		map.box(car,Vector3(side*0.87,1.07,-0.14),Vector3(0.075,0.28,1.01),tone)
		map.box(car,Vector3(side*0.92,1.13,0.20),Vector3(0.034,0.043,0.16),rubber)
		map.box(car,Vector3(side*0.95,1.39,-0.75),Vector3(0.22,0.14,0.09),steel)
		map.box(car,Vector3(side*0.68,0.89,nose-0.017),Vector3(0.25,0.20,0.048),Color("#eee4ba"))
		map.box(car,Vector3(side*0.76,0.74,tail),Vector3(0.15,0.14,0.05),Color("#a34532"))
	for i in 4:
		map.box(car,Vector3(0,0.74+i*0.058,nose-0.027),Vector3(0.87,0.029,0.045),steel)
	for z in [nose-0.08,tail+0.08]:
		map.box(car,Vector3(0,0.55,z),Vector3(1.91,0.13,0.13),trim)
	var mid := (0.36+tail)/2
	if style == "Почтовый фургон":
		Shape.shell(car,[Vector4(0.36,1.38,1.84,1.52),Vector4(0.44,1.39,1.93,1.62),Vector4(tail-0.07,1.39,1.93,1.62),Vector4(tail,1.38,1.84,1.53)],0.19,map.material(tone))
		for side in [-1,1]:
			map.box(car,Vector3(side*0.962,1.62,mid),Vector3(0.02,0.27,tail-0.4),Color("#e3d8b8"))
			map.placard(car,Vector3(side*0.978,1.62,mid),"ПОЧТА   047",0.0039,side*PI/2)
		for x in [-0.47,0.47]:
			map.box(car,Vector3(x,1.40,tail+0.014),Vector3(0.89,1.46,0.028),tone.darkened(0.09))
			map.box(car,Vector3(x*0.30,1.41,tail+0.05),Vector3(0.04,0.43,0.04),trim)
	elif four_by_four:
		map.box(car,Vector3(0,0.91,mid),Vector3(1.81,0.63,tail-0.36),tone)
		Shape.shell(car,[Vector4(0.32,1.49,1.68,0.89),Vector4(0.49,1.54,1.73,0.90),Vector4(1.66,1.54,1.68,0.86)],0.32,map.material(Color("#65664e")))
		for z in [0.42,1.0,1.54]:
			map.box(car,Vector3(0,2.053,z),Vector3(1.52,0.039,0.06),steel)
		for side in [-1,1]:
			map.box(car,Vector3(side*0.74,2.09,0.99),Vector3(0.041,0.065,1.22),steel)
			map.box(car,Vector3(side*0.858,1.56,0.99),Vector3(0.022,0.36,0.79),Color("#414d47"))
		map.cylinder(car,Vector3(0.18,1.23,tail+0.04),0.38,0.38,0.20,rubber,28).rotation.x=PI/2
		map.cylinder(car,Vector3(0.18,1.23,tail+0.15),0.20,0.20,0.02,trim,18).rotation.x=PI/2
	else:
		map.box(car,Vector3(0,0.85,mid),Vector3(1.92,0.15,tail-0.30),Color("#82745e"))
		for side in [-1,1]:
			for z in [0.42,mid,tail-0.05]:
				map.box(car,Vector3(side*0.93,1.18,z),Vector3(0.07,0.77,0.08),steel)
			for i in 3:
				map.box(car,Vector3(side*0.92,0.98+i*0.19,mid),Vector3(0.065,0.14,tail-0.36),Color("#927657"))
		for i in 3:
			map.box(car,Vector3(0,0.98+i*0.19,tail),Vector3(1.88,0.14,0.07),Color("#927657"))
	var wheels: Array[Node3D] = []
	var donor:Node3D=preload("res://assets/vehicles/meridian.glb").instantiate()
	for side in [-1,1]:
		for z in [-axle,axle]:
			var wheel_name:String=("Front" if z<0 else "Rear")+("L" if side<0 else "R")
			var hub:MeshInstance3D=donor.get_node(wheel_name)
			hub.owner=null
			donor.remove_child(hub)
			car.add_child(hub)
			hub.position=Vector3(side*0.85,radius,z)
			hub.scale=Vector3(1.20,radius/0.353,radius/0.353)
			map.surfaces.dress_tyre(hub,0.353)
			wheels.append(hub)
			var arch:=PackedVector3Array()
			for i in 17:
				var angle:=PI*i/16
				arch.append(Vector3(side*0.952,radius+sin(angle)*(radius+0.067),z+cos(angle)*(radius+0.067)))
			preload("res://engine_casting.gd").pipe(map,car,arch,0.028,tone.darkened(0.20))
		map.box(car,Vector3(side*0.68,0.90,nose-0.048),Vector3(0.206,0.15,0.02),Color("#fff3c8"))
		for j in 5:
			map.box(car,Vector3(side*0.68+(j-2)*0.037,0.90,nose-0.061),Vector3(0.005,0.139,0.009),Color("#c8c0a3"))
		var wiper:MeshInstance3D=map.box(car,Vector3(side*0.39,1.235,-0.935),Vector3(0.52,0.018,0.016),rubber)
		wiper.rotation.z=side*0.075
	donor.free()
	traffic.rider(car,Vector3(-0.41,1.02,-0.20),Color("#7a6252"),true)
	car.set_meta("wheels",wheels)
	car.set_meta("wheel_radius",radius)
	return car
