# A hands-off lap by a feedback driver. Keep this separate from the quick smoke test.
extends SceneTree

const Game:=preload("res://game.gd")
const Hills:=preload("res://highlands.gd")
const DT:=1.0/60.0

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var game:=Game.new()
	root.add_child(game)
	game.save_path="user://circuit-test.json"
	game.set_physics_process(false)
	game.new_game()
	for npc in game.world.traffic.cars: npc.hide()
	for bike in [false,true]:
		var vehicle:Node3D=game.moped if bike else game.truck
		var sense:float=-1.0 if bike else 1.0
		var offset:=-2.45*sense
		var start:=Hills.circuit(0,offset)
		vehicle.position=start
		vehicle.rotation=Vector3(0,-sense*PI/2,0)
		var total:=0.0
		var maximum:=0.0
		var target_speed:float=13.0 if bike else 24.0
		var complete:=false
		for tick in 28000:
			var previous:=vehicle.position
			var a:=atan2(previous.x,-previous.z)
			var lookahead:=10.0 if bike else 19.0
			var aim:=Hills.circuit(a+sense*lookahead/Hills.RING,offset)
			var to_target:=vehicle.to_local(aim)
			var steer_error:=atan2(to_target.x,-to_target.z)
			var speed:float=absf(vehicle.speed)
			var throttle:=clampf(0.65+(target_speed-speed)*0.45,0.12,1.0)
			if bike:
				game.moped.ride(DT,throttle,clampf(steer_error*6,-1,1),false,game.truck,0.3)
			else:
				game.truck.drive(DT,throttle,clampf(steer_error*3.0,-1,1),false,3.8,0.14,30,12,game.moped,0.3,false,true)
			total+=vehicle.position.distance_to(previous)
			maximum=maxf(maximum,absf(Hills.radius(vehicle.position)-Hills.RING-offset))
			if maximum>1.3 or (tick>600 and speed<3):
				push_error("Lap interrupted at %s, error %.2f m, speed %.1f"%[vehicle.position,maximum,speed])
				quit(1)
				return
			if total>Hills.PERIMETER*0.98 and vehicle.position.distance_to(start)<0.85:
				complete=true
				break
		print("Moped" if bike else "Pickup",": %.1f m, max lane error %.2f m"%[total,maximum])
		if not complete:
			quit(1)
			return
		game.moped.stop()
		if not bike: game.truck.position=Game.World.GARAGE
	game.weather.patter.stop()
	await create_timer(0.18).timeout
	game.queue_free()
	await process_frame
	await process_frame
	quit(0)
