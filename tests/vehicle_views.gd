extends SceneTree

func _initialize() -> void:
	shoot.call_deferred()

func shoot() -> void:
	var world := preload("res://world.gd").new()
	root.add_child(world)
	world.build()
	var truck := preload("res://pickup.gd").new()
	world.add_child(truck)
	truck.build(world)
	truck.position = Vector3(5,0,13)
	truck.rotation.y = -0.5
	truck.hood.rotation.x = 0
	var bike := preload("res://moped.gd").new()
	world.add_child(bike)
	bike.build(world)
	bike.position = Vector3(5,0,20)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	camera.fov = 39
	for vehicle in [truck,bike]:
		var aim: Vector3 = vehicle.position + Vector3.UP*(1.0 if vehicle == truck else 0.61)
		camera.position = aim + (Vector3(-4.4,1.8,4.7) if vehicle == truck else Vector3(1.9,0.52,-2.1))
		camera.look_at(aim)
		for frame in 5:
			await RenderingServer.frame_post_draw
		var path := OS.get_environment("RUNNER_TEMP").path_join("views").path_join("pickup.png" if vehicle == truck else "moped.png")
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
	var ok: bool = await check_glass(world,camera)
	quit(0 if ok else 1)

# Photograph one pane over a two-tone target at two angles. Both patches stay
# covered at grazing incidence, so the change in contrast comes from the glass.
func check_glass(world, camera: Camera3D) -> bool:
	var fixture := Node3D.new()
	world.add_child(fixture)
	fixture.position = Vector3(0,3200,0)
	for side in [-1,1]:
		var color := Color("#212121") if side < 0 else Color("#ededed")
		var target: MeshInstance3D = world.box(fixture,Vector3(side*2,0,-5),Vector3(4,4,0.12),color)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = color
		target.material_override = ink
	camera.global_position = fixture.position+Vector3.BACK*6.0
	camera.rotation = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.3
	var pane: MeshInstance3D = world.box(fixture,Vector3.ZERO,Vector3(0.008,3.8,9.0),Color.WHITE)
	pane.material_override = world.surfaces.glass(true,true)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.hide()
	var clear := await target_contrast()
	pane.show()
	pane.rotation.y = PI/2
	var straight := await target_contrast()
	pane.rotation.y = deg_to_rad(13.0)
	var grazing := await target_contrast()
	print("Glazing contrast (open, normal, grazing): ",Vector3(clear,straight,grazing))
	return clear > 0.5 and straight > clear*0.78 and straight < clear-0.007 and grazing < straight-0.05

func target_contrast() -> float:
	for frame in 4:
		await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	var center := Vector2i(pixels.get_width()/2,pixels.get_height()/2)
	var step_x := maxi(2,pixels.get_height()/12)
	return pixels.get_pixel(center.x+step_x,center.y).get_luminance()-pixels.get_pixel(center.x-step_x,center.y).get_luminance()
