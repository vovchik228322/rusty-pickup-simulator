extends SceneTree

const Game:=preload("res://game.gd")
const DT:=1.0/60
var g:=Game.new()
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

# Level road, same dry surface and full tank. No head start, traffic or cargo.
func sprint(upgrades:Array) -> Vector3:
	g.installed.fill(false)
	for i in upgrades: g.installed[i]=true
	g.truck.suspension.heavy_duty=g.installed[9]
	g.truck.position=Vector3(2.45,0,660)
	g.truck.rotation=Vector3.ZERO
	g.truck.speed=0
	g.truck.dynamics.reset()
	g.truck.reset_suspension()
	g.ignition=true
	g.gear=1
	g.clutch=1.0
	g.driving=true
	g.video.counter=true
	g.fuel=24
	g.heat=20
	g.wear=0
	g.rpm=750
	var times:=Vector3.ZERO
	for i in 4200:
		g.drive_step(DT,1.0,0,false)
		g.tick_engine(DT)
		var kph:=g.truck.ground_speed()*3.6
		if times.x==0 and kph>=60: times.x=(i+1)*DT
		if times.y==0 and kph>=100: times.y=(i+1)*DT
		times.z=maxf(times.z,kph)
		if g.truck.position.z<=-540: break
	print("Upgrades ",upgrades,"   0–60 %.2f s   0–100 %.2f s   peak %.2f km/h"%[times.x,times.y,times.z])
	check(g.ignition and g.fuel>0 and times.y>0 and g.truck.position.z<=-540,"Failed straight run")
	check(absf(g.video.sprint_seconds-times.y)<=DT+0.001 and not g.video.accelerating,"F3 acceleration timer")
	check(absf(rad_to_deg(g.truck.speed_hand.rotation.z)-(126-252*g.truck.ground_speed()*3.6/180))<0.1,"Dial calibration")
	return times

func run() -> void:
	root.add_child(g)
	g.set_physics_process(false)
	g.save_path="user://powertrain-test.json"
	g.new_game()
	g.weather.restore({"target":0})
	for car in g.world.traffic.cars: car.hide()
	for i in g.shop.bolts.size(): g.shop.bolts[i]=g.shop.PARTS[i][2]
	g.shop.reservoirs.fill(100)
	var stock:=sprint([])
	var intake:=sprint([0])
	var turbo:=sprint([4])
	var headers:=sprint([7])
	var engine:=sprint([0,4,7])
	var full:=sprint(range(g.installed.size()))
	check(stock.z>104 and stock.z<108,"Stock top speed changed")
	for kit in [intake,turbo,headers]:
		check(kit.y<stock.y and kit.z>stock.z,"Engine upgrade failed to improve both measures")
	check(engine.z>160 and engine.y<6.2 and full.z>=engine.z-0.1,"Engine upgrade too slow")
	check(full.y<5.6 and full.z<180 and full.y<engine.y,"Wide tyres or top speed")
	g.manual=true
	g.gear=1
	g.drive_step(DT,1.0,0,false)
	check(g.gear==1,"Automatic shift in manual mode")
	g.weather.patter.stop()
	g.queue_free()
	await process_frame
	await process_frame
	if failures==0: print("POWERTRAIN: PASS")
	quit(1 if failures else 0)
