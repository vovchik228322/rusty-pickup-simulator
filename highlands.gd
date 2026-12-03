extends RefCounted

const ROAD_Z := -347.0

# Raised ground ends before the farm, lake and highway. The track is level across its width.
static func height(at: Vector3) -> float:
	var x := at.x
	var z := maxf(absf(at.z - ROAD_Z) - 4.0, 0)
	if x <= 24 or x >= 240 or z >= 56:
		return 0
	var ridge := 0.0
	for hill: Vector3 in [Vector3(85,61,9), Vector3(177,63,14)]:
		var ratio := (x-hill.x)/hill.y
		var d := maxf(0, 1.0 - ratio*ratio)
		ridge += hill.z*d*d
	var fade := 1.0 - smoothstep(0,56,z)
	return ridge * fade

static func grade(at: Vector3, direction: Vector3) -> float:
	return (height(at + direction) - height(at - direction)) * 0.5

static func build(world) -> void:
	var land := SurfaceTool.new()
	var road := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cell edges at the shoulders keep the dirt surface flush with the surrounding hills.
	var rows := [-60.0,-52.0,-44.0,-36.0,-28.0,-20.0,-12.0,-7.0,-3.5,3.5,7.0,12.0,20.0,28.0,36.0,44.0,52.0,60.0]
	for x in range(24,240,3):
		for j in rows.size()-1:
			var surface := road if rows[j] == -3.5 else land
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var p := Vector3(x+3*corner.x,0,ROAD_Z+float(rows[j+corner.y]))
				p.y = height(p)
				surface.set_normal(Vector3(-grade(p,Vector3.RIGHT),1,-grade(p,Vector3.BACK)).normalized())
				surface.set_uv(Vector2(p.x,p.z))
				surface.add_vertex(p)
	for surface in [land,road]:
		var tile := MeshInstance3D.new()
		surface.index()
		tile.mesh = surface.commit()
		tile.material_override = world.material(Color("#a78d60") if surface == road else Color("#747d4e"))
		world.add_child(tile)
		tile.create_trimesh_collision()
	for x in range(36,236,16):
		for edge in [-1,1]:
			var p := Vector3(x,0,ROAD_Z+edge*4.3)
			p.y = height(p)
			world.box(world,p+Vector3.UP*0.42,Vector3(0.13,0.84,0.13),Color("#d6c6a9"))
			world.box(world,p+Vector3.UP*0.67,Vector3(0.14,0.15,0.14),Color("#9a5c3c"))

	var grove := Node3D.new()
	world.add_child(grove)
	var rng := RandomNumberGenerator.new()
	rng.seed = 306
	for i in 95:
		var at := Vector3(rng.randf_range(35,230),0,ROAD_Z + rng.randf_range(9,53) * (-1 if i%2 else 1))
		if world.blocked(at,2.0):
			continue
		at.y = height(at)
		var tall := rng.randf_range(3.2,6.6)
		var trunk: MeshInstance3D = world.cylinder(grove,at+Vector3.UP*tall*0.27,0.15,0.11,tall*0.54,Color("#604c3a"),8)
		var trunk_shape := CylinderShape3D.new()
		trunk_shape.radius = 0.15
		trunk_shape.height = tall*0.54
		world.add_surface_collision(trunk,trunk_shape)
		world.obstacles.append(Rect2(at.x-0.15,at.z-0.15,0.30,0.30))
		var green := Color("#445d43").lightened(rng.randf_range(0,0.11))
		for tier in 3:
			world.cylinder(grove,at+Vector3.UP*tall*(0.47+tier*0.16),tall*(0.23-tier*0.04),0.02,tall*0.41,green.lightened(tier*0.045),8)
