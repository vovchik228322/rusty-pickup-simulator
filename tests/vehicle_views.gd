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
	quit()
