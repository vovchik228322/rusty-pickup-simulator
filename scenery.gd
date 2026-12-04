extends RefCounted

var crowns: Array[Mesh] = []
var foliage := StandardMaterial3D.new()

func crown(seed_value: int) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var canopy := SurfaceTool.new()
	canopy.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in 12:
		var level := tier/11.0
		var length := 0.235*pow(1.0-level,0.64)+0.024
		var y := 0.28+0.69*level
		var angle := rng.randf()*TAU
		var count := 7 if tier<9 else 5
		for branch in count:
			angle += TAU/count+rng.randf_range(-0.15,0.15)
			var direction := Vector3(cos(angle),0,sin(angle))
			var lateral := Vector3(-direction.z,0,direction.x)
			var reach := length*rng.randf_range(0.82,1.14)
			var origin := Vector3.UP*(y+rng.randf_range(-0.019,0.019))
			var normal := (Vector3.UP+direction*0.68).normalized()
			# A bent, folded bough catches the light along its spine.
			for strip in 2:
				for half in 2:
					for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
						var u: float = (half+corner.x)*0.5
						var t: float = (strip+corner.y)*0.5
						var side := 2*u-1
						var p := origin+direction*(reach*t)+lateral*(side*reach*0.53)
						p.y += reach*(0.12*t-0.60*sin(t*PI*0.70)-0.25*absf(side))
						var light := 0.72+0.23*t+0.13*level
						canopy.set_color(Color(light,light,light))
						canopy.set_normal((normal+lateral*side*0.25).normalized())
						canopy.set_uv(Vector2(u,1-t))
						canopy.add_vertex(p)
	canopy.index()
	canopy.set_material(foliage)
	return canopy.commit()

func plant(parent: Node3D, at: Vector3, tall: float, world, radius: float, crown_width := 1.0) -> void:
	if crowns.is_empty():
		foliage.albedo_texture = preload("res://assets/materials/spruce_bough.png")
		foliage.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		foliage.alpha_scissor_threshold = 0.31
		foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
		foliage.vertex_color_use_as_albedo = true
		foliage.roughness = 0.91
		for i in 4:
			crowns.append(crown(1187+i))
	var index := absi(roundi(at.x*29+at.z*13))
	var top := MeshInstance3D.new()
	top.mesh = crowns[index%crowns.size()]
	top.position = at
	top.scale = Vector3(crown_width,1,crown_width)*tall
	top.rotation.y = fmod(index*0.13,TAU)
	parent.add_child(top)
	var trunk: MeshInstance3D = world.cylinder(parent,at+Vector3.UP*(tall*0.47),radius,radius*0.19,tall*0.94,Color("#604c3a"),8)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = tall*0.94
	world.add_surface_collision(trunk,shape)
	world.obstacles.append(Rect2(at.x-radius,at.z-radius,2*radius,2*radius))

func horizon(world) -> void:
	var range_mesh := SurfaceTool.new()
	range_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var noise := FastNoiseLite.new()
	noise.seed = 2577
	noise.frequency = 0.0032
	for row in 6:
		var ring := PackedVector3Array()
		for i in 192:
			var a := TAU*i/192.0
			var axis := Vector2(cos(a),sin(a))
			var foothill := 1530.0/maxf(absf(axis.x),absf(axis.y))
			var radius := foothill+row*88.0
			var contour := noise.get_noise_2d(axis.x*1450+row*19,axis.y*1450+row*63)
			var elevation: float = [-34,44,115,179,128,175][row]
			var height := elevation+contour*(30+row*34)
			ring.append(Vector3(radius*axis.x,height,radius*axis.y))
		rings.append(ring)
	for row in rings.size()-1:
		for i in 192:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				range_mesh.add_vertex(rings[row+corner.y][(i+corner.x)%192])
	range_mesh.index()
	range_mesh.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = range_mesh.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#57665e")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain.material_override = mat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(terrain)

# Four shared, weathered stone meshes. Longitude wraps without a UV seam because
# the material projects its mineral grain from world coordinates.
func granite_point(direction: Vector3, noise: FastNoiseLite) -> Vector3:
	var d := direction
	var ripple := noise.get_noise_3dv(d*2.1)*0.14+noise.get_noise_3dv(d*6.8)*0.052
	var p := Vector3(signf(d.x)*pow(absf(d.x),0.79),signf(d.y)*pow(absf(d.y),0.83),signf(d.z)*pow(absf(d.z),0.82))*(1+ripple)
	# A broken plane on one side interrupts the rounded glacial outline.
	var face := Vector3(0.65,0.72,-0.23).normalized()
	return p-face*maxf(0,p.dot(face)-0.84)

func boulder_mesh(seed_value: int, mineral: Material) -> Mesh:
	var noise := FastNoiseLite.new()
	noise.seed=seed_value
	noise.frequency=1.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions := PackedVector3Array()
	var cols := 36
	var rows := 19
	for row in range(1,rows):
		var lat := -PI/2+PI*row/rows
		for col in cols:
			var azimuth := TAU*col/cols
			positions.append(granite_point(Vector3(cos(lat)*cos(azimuth),sin(lat),cos(lat)*sin(azimuth)),noise))
	var bottom := positions.size()
	positions.append(granite_point(Vector3.DOWN,noise))
	var top := positions.size()
	positions.append(granite_point(Vector3.UP,noise))
	for vertex in positions:
		surface.add_vertex(vertex)
	for col in cols:
		var n := (col+1)%cols
		for idx in [bottom,n,col]:
			surface.add_index(idx)
		for row in range(rows-2):
			var a := row*cols
			for idx in [a+col,a+n,a+cols+n,a+col,a+cols+n,a+cols+col]:
				surface.add_index(idx)
		var upper := (rows-2)*cols
		for idx in [upper+col,upper+n,top]:
			surface.add_index(idx)
	surface.generate_normals()
	surface.set_material(mineral)
	return surface.commit()

func outcrops(world) -> void:
	var mineral := ShaderMaterial.new()
	mineral.shader=preload("res://assets/granite.gdshader")
	mineral.set_shader_parameter("stone",preload("res://assets/materials/granite.jpg"))
	mineral.set_shader_parameter("relief",preload("res://assets/materials/granite_n.png"))
	mineral.set_shader_parameter("moss",preload("res://assets/materials/pasture.jpg"))
	var stones: Array[Mesh] = []
	for i in 4:
		stones.append(boulder_mesh(3199+i,mineral))
	var rng := RandomNumberGenerator.new()
	rng.seed=49903
	for center: Vector2 in [Vector2(-16,-32),Vector2(-19,-161),Vector2(35,-205),Vector2(-18,-340),Vector2(-22,-414),Vector2(70,-334),Vector2(147,-362),Vector2(222,-333),Vector2(279,-391)]:
		for i in 6:
			var at := Vector3(center.x+rng.randf_range(-4.3,4.3),0,center.y+rng.randf_range(-3.3,3.3))
			var width := rng.randf_range(0.44,1.8) if i!=0 else 2.4
			if world.blocked(at,width+0.5):
				continue
			var form := Vector3(width,width*rng.randf_range(0.45,0.79),width*rng.randf_range(0.69,1.12))
			at.y=world.Hills.height(at)-form.y*0.15
			var rock := MeshInstance3D.new()
			rock.mesh=stones[i%stones.size()]
			rock.scale=form
			rock.rotation.y=rng.randf()*TAU
			rock.position=at
			world.add_child(rock)
			rock.visibility_range_end=420.0
			rock.create_trimesh_collision()
			world.obstacles.append(Rect2(at.x-form.x*0.82,at.z-form.z*0.82,1.64*form.x,1.64*form.z))
