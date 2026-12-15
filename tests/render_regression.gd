extends SceneTree

const Game:=preload("res://game.gd")
var g:=Game.new()
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func hits(point:Vector2,radius:float,rects:Array) -> Array:
	var contacts:=[]
	for rect:Rect2 in rects:
		if rect.grow(radius).has_point(point): contacts.append(rect)
	return contacts

func check_grid() -> void:
	var w:=g.world
	var radii:=[0.24,0.36,0.91,5.0,6.0]
	# Compare the actual contact list, including priority for overlapping boxes.
	for i in w.obstacles.size():
		var rect:Rect2=w.obstacles[i]
		var r:float=radii[i%radii.size()]
		for point:Vector2 in [rect.position-Vector2.ONE*(r-0.01),rect.end+Vector2.ONE*(r-0.01),rect.get_center()]:
			var local:=w.nearby(Vector3(point.x,0,point.y),r)
			check(hits(point,r,w.obstacles)==hits(point,r,local),"Grid mismatch near %s"%point)
	var box:=Rect2(-32,-64,64,96)
	w.obstacles.append(box)
	check(box in w.nearby(Vector3(-32.8,0,-64.8),0.91),"Missing across cell edge")
	w.obstacles.pop_back()
	check(box not in w.nearby(Vector3.ZERO,0.24),"Removed footprint left in grid")

func check_settings() -> void:
	var v:=g.video
	g.menu("settings")
	g.menu("video")
	g.key(KEY_ESCAPE)
	check(g.hud.mode=="settings","Video navigation")
	g.key(KEY_ESCAPE)
	g.hud.hide_menu()
	v.mode=1
	v.limit=60
	v.counter=false
	v.shadows=2
	v.distance=750
	v.apply(g)
	check(Engine.max_fps==60 and g.camera.far==750,"Video settings did not apply")
	v.adjust(20)
	v.adjust(60)
	check(v.scale_percent==100,"Short stall reduced resolution")
	for i in 12: v.adjust(38)
	check(v.scale_percent==70,"Scale should bottom out at 70 percent")
	for i in 32: v.adjust(60)
	check(v.scale_percent==100,"Scale should recover")
	g.key(KEY_F3)
	check(v.meter.visible,"F3 did not enable counter")
	v.limit=165
	v.mode=0
	v.counter=false
	v.load_profile()
	check(v.counter and v.limit==60 and v.mode==1,"Video profile round trip")
	g.new_game()
	check(v.counter and v.mode==1,"New game reset the profile")

func run() -> void:
	g.video.profile_path="user://video-test.cfg"
	g.save_path="user://render-test.json"
	root.add_child(g)
	g.set_physics_process(false)
	g.new_game()
	check_grid()
	check_settings()
	g.weather.patter.stop()
	g.queue_free()
	await process_frame
	await process_frame
	if failures==0: print("RENDER REGRESSION: PASS")
	quit(1 if failures else 0)
