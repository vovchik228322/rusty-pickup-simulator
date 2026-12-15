# Run alone, using the same display backend, window size and driver for both versions.
extends SceneTree
const Game:=preload("res://game.gd")
var g:=Game.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var start:=Time.get_ticks_msec()
	root.add_child(g)
	g.set_physics_process(false)
	g.save_path="user://render-benchmark.json"
	# Use stock settings regardless of the locally saved profile.
	if "video" in g:
		g.get("video").mode=0
		g.get("video").limit=165
		g.get("video").shadows=0
		g.get("video").distance=2700
		g.get("video").counter=false
		g.get("video").apply(g)
	g.new_game()
	print("BUILD ms ",Time.get_ticks_msec()-start," nodes ",get_node_count()," obstacles ",g.world.obstacles.size())
	if DisplayServer.get_name()=="headless":
		var loops:=300
		for mode in ["walking","driving","moped"]:
			g.driving=mode=="driving"
			g.riding=mode=="moped"
			g.truck.position=Vector3(2.4,0,-200)
			var times:=[]
			for i in loops:
				var now:=Time.get_ticks_usec()
				g._physics_process(1.0/60)
				times.append(Time.get_ticks_usec()-now)
			times.sort()
			print(mode," tick us mean ",mean(times)," median ",times[150]," p95 ",times[285])
	else:
		for mode in ["garage","town","cab","ring"]:
			g.driving=mode=="cab"
			g.weather.restore({"target":2 if mode=="cab" else 0})
			g.yaw=PI if mode=="garage" else 0.0
			g.pitch=-0.12
			g.hunter.position=g.START if mode=="garage" else Vector3(2.5,0,45)
			g.truck.position=g.World.GARAGE if mode=="garage" else Vector3(2.45,0,-25)
			g.truck.rotation.y=0 if mode!="garage" else PI/2
			if mode=="ring": g.hunter.position=Vector3(720,0,1)
			g.truck.hood.rotation.x=1.13 if mode=="garage" else 0
			g.truck.screen.restore({"water":0.65 if mode=="cab" else 0.0})
			g.world.update_daylight(0.19,g.weather.air.x,g.weather.air.z)
			g.guide.update(g,1.0)
			g.update_camera()
			g.weather.render_weather(g)
			var times:=[]
			var calls:=[]
			var prims:=[]
			var t:=Time.get_ticks_usec()
			# Ignore the first five frames for shader compilation and
			# camera cuts. Update the mirrors on a fixed 60 Hz timeline.
			for i in 23:
				g.update_camera(1.0/60)
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec()
				if i>=5:
					times.append((now-t)/1000.0)
					calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
					prims.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
				t=now
			times.sort()
			print(mode," ms median ",times[9]," mean ",snappedf(mean(times),0.1),
				" draws ",int(mean(calls))," tri ",int(mean(prims)),
				" draws min/max ",calls.min(),"/",calls.max())
	g.weather.patter.stop()
	g.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0)

func mean(values:Array) -> float:
	return float(values.reduce(func(a,b): return a+b))/values.size()
