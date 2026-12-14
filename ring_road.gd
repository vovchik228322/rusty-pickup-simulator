extends RefCounted

const Hills:=preload("res://highlands.gd")
const SEGMENTS:=720

static func build(world) -> void:
	# The graded terrain already supplies the collision surface. Join the last
	# section directly to the first, with no endpoint or invisible transport.
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		for side in [-5.0,5.0]:
			strip.set_normal(Vector3.UP)
			strip.add_vertex(Hills.circuit(TAU*i/SEGMENTS,side)+Vector3.UP*0.016)
	for i in SEGMENTS:
		var j:=2*((i+1)%SEGMENTS)
		var a:=i*2
		for index in [a,a+1,j,j,a+1,j+1]:
			strip.add_index(index)
	var road:=MeshInstance3D.new()
	road.mesh=strip.commit()
	road.material_override=world.road_material
	road.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(road)
	roadside(world)
	service_yard(world)
	signboard(world,Vector3(8,0,-684),0,"КОЛЬЦО   4,52 км\n← Сервис      АЗС →")
	signboard(world,Vector3(-8,0,684),PI,"КОЛЬЦО   4,52 км\n← АЗС      Сервис →")
	signboard(world,Vector3(-18,0,18),PI/2,"Сервис   730 м\nКольцо   ↑")
	signboard(world,Vector3(602,0,-340),-PI/2,"КОЛЬЦО\nАЗС   →")
	for i in 2:
		var direction:=1.0 if i==0 else -1.0
		signboard(world,Vector3(728,0,38*direction),0 if i==0 else PI,"АЗС «ВОСТОК»\n40 м")
		signboard(world,Vector3(-728,0,10+38*direction),0 if i==0 else PI,"СЕРВИС «ЗАПАД»\n40 м")
		signboard(world,Vector3(33*direction,0,-728),direction*PI/2,"В ПОСЁЛОК   "+("←" if i==0 else "→"))
		signboard(world,Vector3(33*direction,0,728),direction*PI/2,"В ПОСЁЛОК   "+("→" if i==0 else "←"))

static func signboard(world, at:Vector3, yaw:float, words:String) -> void:
	var post:=Node3D.new()
	world.add_child(post)
	post.position=at
	post.rotation.y=yaw
	for x in [-1.4,1.4]:
		world.box(post,Vector3(x,1.25,0),Vector3(0.1,2.5,0.12),Color("#9b9c8b"))
	world.box(post,Vector3(0,2.55,0),Vector3(5.18,1.63,0.16),Color("#e2e4d7"))
	world.box(post,Vector3(0,2.55,0.09),Vector3(5.05,1.50,0.045),Color("#175260"))
	var lettering:Label3D=world.placard(post,Vector3(0,2.55,0.121),words,0.012)
	lettering.outline_size=3
	lettering.visibility_range_end=185

static func roadside(world) -> void:
	var sites:=PackedVector3Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1804
	var grove:=Node3D.new()
	world.add_child(grove)
	for i in 144:
		var angle:=TAU*i/144.0
		var point:=Hills.circuit(angle)
		if absf(point.x)<24 or absf(point.z)<55 or (point.x>0 and absf(point.z-Hills.ROAD_Z)<24):
			continue
		for side in [-1,1]:
			sites.append(Hills.circuit(angle,6.35*side))
		var tree:=Hills.circuit(angle,rng.randf_range(14,32)*(-1 if i%2 else 1))
		tree.y=Hills.height(tree)
		world.scenery.plant(grove,tree,rng.randf_range(4.5,10.0),world,0.21)
	# Two draw calls for the delineators along the entire loop.
	for band in [false,true]:
		var box:=BoxMesh.new()
		box.size=Vector3(0.16,0.16,0.16) if band else Vector3(0.14,0.95,0.14)
		box.material=world.material(Color("#d76624") if band else Color("#dddcc9"))
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=box
		batch.instance_count=sites.size()
		for i in sites.size():
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,sites[i]+Vector3.UP*(0.78 if band else 0.475)))
		var line:=MultiMeshInstance3D.new()
		line.multimesh=batch
		world.add_child(line)

static func service_yard(world) -> void:
	var site:=Hills.WEST_SERVICE
	world.box(world,site+Vector3.DOWN*0.035,Vector3(24,0.10,22),Color("#797873"))
	world.building(site+Vector3(0,0,-10),"СЕРВИС   /   ЗАПАД",Color("#446f73"))
	for x in [-6,-1.7,1.7,6]:
		world.box(world,site+Vector3(x,0.019,1),Vector3(0.1,0.008,8.0),Color("#eddba4"))
	world.solid(site+Vector3.UP*0.62,Vector3(1.05,1.24,0.74),Color("#b74931"))
	world.box(world,site+Vector3.UP*1.35,Vector3(1.13,0.25,0.8),Color("#303c3e"))
	world.placard(world,site+Vector3(0,1.1,0.385),"РЕМОНТ",0.005)
	for x in [-5,5]:
		for i in 3:
			world.cylinder(world,site+Vector3(x,0.15+0.29*i,-4.5),0.42,0.42,0.28,Color("#272c2a"),24)
