# Render a moving calibration board beside real traffic through each mirror.
# Run with Godot's Compatibility renderer and a 1280x720 window.
extends SceneTree

const Game:=preload("res://game.gd")
var game:Game
var target:MeshInstance3D
var ink:=StandardMaterial3D.new()

func _initialize() -> void:
	test.call_deferred()

func measure(index:int, point:Vector3) -> float:
	target.global_position=game.truck.to_global(point)
	game.update_camera(0.1)
	for i in 3: await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var camera:=game.camera
	var mirror:MeshInstance3D=game.truck.mirrors.panes[index]
	var center:=camera.unproject_position(mirror.global_position)
	var sx:=0.0
	var count:=0
	var half_width:=0.19 if index==0 else 0.11
	var extent:=absf(camera.unproject_position(mirror.to_global(Vector3.RIGHT*half_width)).x-center.x)
	for y in range(maxi(0,int(center.y-50)),mini(frame.get_height(),int(center.y+50))):
		for x in range(maxi(0,int(center.x-extent)),mini(frame.get_width(),int(center.x+extent))):
			var rgb:=frame.get_pixel(x,y)
			if rgb.r>0.56 and rgb.g<0.24 and rgb.b>0.56:
				sx+=x-center.x
				count+=1
	return sx/count if count>6 else INF

func test() -> void:
	game=Game.new()
	root.add_child(game)
	game.save_path="user://mirror-test.json"
	game.new_game()
	game.set_physics_process(false)
	game.hud.hide()
	game.weather.restore({"target":0})
	game.weather.render_weather(game)
	game.driving=true
	game.truck.position=Vector3(2,0,320)
	game.truck.rotation=Vector3.ZERO
	game.truck.hood.rotation.x=0
	game.pitch=-0.065
	target=game.world.box(game.world,Vector3.ZERO,Vector3(0.75,0.69,0.03),Color.WHITE)
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color.MAGENTA
	target.material_override=ink
	var failed:=false
	for i in 3:
		game.yaw=[0.0,0.77,-1.05][i]
		var point:Vector3=[Vector3(0,1.3,8),Vector3(-3.2,1.2,6),Vector3(3.2,1.2,6)][i]
		var left:=await measure(i,point-Vector3.RIGHT*1.25)
		var right:=await measure(i,point+Vector3.RIGHT*1.25)
		print("Mirror ",i," projected target offsets ",left," -> ",right)
		if not is_finite(left) or not is_finite(right) or left>=-2 or right<=2:
			failed=true
			push_error("Missing or reversed reflection in mirror %d"%i)
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
