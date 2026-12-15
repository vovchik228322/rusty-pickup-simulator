extends SceneTree

const Game:=preload("res://game.gd")
const Hills:=preload("res://highlands.gd")
const Cup:=preload("res://winter_cup.gd")
const DT:=1.0/60
var g:=Game.new()
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func lap(bike:bool,tuned:bool) -> void:
	g.riding=bike
	g.driving=not bike
	g.ignition=not bike
	g.installed.fill(tuned)
	g.truck.position=Game.World.GARAGE
	g.truck.speed=0
	g.gear=1
	g.fuel=24
	g.wear=0.0
	g.heat=20
	g.truck.dynamics.reset()
	g.moped.reset()
	var vehicle:Node3D=g.moped if bike else g.truck
	var angle:=Cup.START-0.09
	vehicle.position=Hills.circuit(angle,-2.45)
	vehicle.rotation=Vector3(0,-angle-PI/2,0)
	g.truck.reset_suspension()
	g.key(KEY_P)
	check(g.hud.mode=="cup","Cup entry key")
	check(g.cup.enter(g) and not g.start_cab(),"Start or taxi exclusion")
	var before:=g.money
	var old_rank:=Cup.rank_for(int(bike),g.cup.best(int(bike)))
	for i in 27000:
		var a:=atan2(vehicle.position.x,-vehicle.position.z)
		var aim:=Hills.circuit(a+(10.0 if bike else 19.0)/Hills.RING,-2.45)
		var local:=vehicle.to_local(aim)
		var steer:=clampf(atan2(local.x,-local.z)*(6 if bike else 3),-1,1)
		if bike: g.moped.ride(DT,1.0,steer,false,g.truck,0.3)
		else:
			g.drive_step(DT,1.0,steer,false)
			g.tick_engine(DT)
		g.cup.advance(g,DT)
		if not g.cup.active: break
		if i>900 and vehicle.get("speed")<1.0: break
	print("Lap ",g.cup.result," splits ",g.cup.splits.size()," fuel ",g.fuel)
	check(not g.cup.active and g.cup.splits.size()==12,"Did not pass all checkpoints")
	check(g.cup.penalty==0.0,"Penalty on a clean lap")
	var level:=Cup.rank_for(int(bike),g.cup.best(int(bike)))
	check(level>=2,"Clean lap should win at least silver")
	if bike or tuned: check(level==3,"Gold threshold unreachable")
	check(g.money-before==Cup.PRIZES[int(bike)][level]-Cup.PRIZES[int(bike)][old_rank],"Award calculation")
	g.cup.cancel()

func run() -> void:
	root.add_child(g)
	g.set_physics_process(false)
	g.save_path="user://winter-cup-test.json"
	g.new_game()
	check(not g.cup.enter(g),"Entered on foot")
	var at:=Cup.gate(0)
	var step:=at.cross(Vector3.UP).normalized()
	check(is_equal_approx(Cup.crossing(at-step,at+step,at),0.5),"Missed start")
	check(Cup.crossing(at+step,at-step,at)<0,"Reversed pass")
	var side:=at.normalized()*5.6
	check(Cup.crossing(at+side-step,at+side+step,at)<0,"Missed outside post")
	g.riding=true
	g.moped.position=at-step
	g.cup.enter(g)
	g.moped.position=at+step
	g.cup.advance(g,DT)
	g.moped.position+=at.normalized()*8
	g.cup.advance(g,DT)
	check(g.cup.sector==1 and is_equal_approx(g.cup.penalty,2*DT),"Off-track penalty")
	var time:=g.cup.elapsed
	g.menu("map")
	g._physics_process(DT)
	check(g.cup.elapsed==time,"Map should pause timing")
	g.recover()
	check(not g.cup.active and g.cup.arch==null,"Recovery should cancel attempt")
	for npc in g.world.traffic.cars: npc.hide()
	for i in g.shop.bolts.size(): g.shop.bolts[i]=g.shop.PARTS[i][2]
	g.shop.reservoirs.fill(100)
	lap(false,false)
	lap(false,true)
	lap(true,false)
	var prize:=g.money
	var pbs:=g.cup.records.duplicate(true)
	g.cup.finish(g)
	check(g.money==prize,"Same rank paid twice")
	g.cup.restore([])
	check(g.load_game(),"Load after a lap")
	for kind in 2:
		check(g.cup.records[kind].size()==12 and is_equal_approx(g.cup.best(kind),pbs[kind].back()),"Lost best time")
	g.new_game()
	check(g.cup.best(0)==0 and g.cup.best(1)==0,"Old records in new game")
	g.weather.patter.stop()
	g.queue_free()
	await process_frame
	await process_frame
	if failures==0: print("WINTER CUP: PASS")
	quit(1 if failures else 0)
