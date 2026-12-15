extends Node

# The video profile belongs to this PC and survives starting a new game.
var profile_path := "user://video.cfg"
const CAPS := [165,144,120,90,60,45,30]
const MODES := ["100%","Авто • 70–100%","85%","70%"]
const SHADOWS := ["Сбалансированные","Максимальные","Экономные"]
const SCALES := [100,100,85,70]
var mode := 0
var shadows := 0
var limit := 165
var distance := 2700
var counter := false
var scale_percent := 100
var meter: Label
var previous_us := 0
var samples := 0
var elapsed := 0.0
var pressure := 0
var accelerating := false
var sprint_seconds := 0.0

func build(game) -> void:
	meter=game.hud.label("",17,Color("#b7efce"))
	meter.position=Vector2(941,25)
	meter.size.x=309
	meter.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	game.hud.hud.add_child(meter)
	load_profile()
	apply(game)

func load_profile() -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(profile_path)!=OK: return
	mode=clampi(int(cfg.get_value("video","mode",0)),0,MODES.size()-1)
	shadows=clampi(int(cfg.get_value("video","shadows",0)),0,SHADOWS.size()-1)
	limit=int(cfg.get_value("video","fps",165))
	if limit not in CAPS: limit=165
	distance=750 if cfg.get_value("video","distance",2700)==750 else 2700
	counter=cfg.get_value("video","counter",false)==true

func save_profile() -> void:
	var cfg:=ConfigFile.new()
	cfg.set_value("video","mode",mode)
	cfg.set_value("video","shadows",shadows)
	cfg.set_value("video","fps",limit)
	cfg.set_value("video","distance",distance)
	cfg.set_value("video","counter",counter)
	if cfg.save(profile_path)!=OK: push_warning("Не удалось сохранить настройки графики")

func apply(game) -> void:
	Engine.max_fps=limit
	game.camera.far=distance
	meter.visible=counter
	var sun:DirectionalLight3D=game.world.sunlight
	sun.directional_shadow_mode=[DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,DirectionalLight3D.SHADOW_ORTHOGONAL][shadows]
	sun.directional_shadow_split_1=0.1 if shadows==1 else 0.17
	sun.directional_shadow_max_distance=36 if shadows==2 else 66
	rescale(SCALES[mode])

func rescale(percent:int) -> void:
	scale_percent=percent
	get_viewport().scaling_3d_scale=percent/100.0
	pressure=0
	previous_us=0

# Time a standing start in simulation seconds, interpolating the exact
# 100 km/h crossing. A pause or a different graphics cap cannot change it.
func sprint(before:float,after:float,dt:float) -> void:
	if before<0.03 or after<=0:
		accelerating=after>0 and before>=0 and after>before
		sprint_seconds=0.0
	if not accelerating: return
	if after>=100.0/3.6 and after>before:
		sprint_seconds+=dt*clampf((100.0/3.6-before)/(after-before),0,1)
		accelerating=false
	else:
		sprint_seconds+=dt

func reset_sprint() -> void:
	accelerating=false
	sprint_seconds=0.0

func toggle_meter() -> void:
	reset_sprint()
	counter=not counter
	meter.visible=counter
	previous_us=0
	save_profile()

# Require several half-second windows before reallocating GPU buffers.
# Wait longer when recovering and respect a deliberately low frame cap.
func adjust(fps:float) -> void:
	var target:=minf(limit,60)
	if fps<target*0.86 and scale_percent>70:
		pressure=mini(0,pressure)-1
	elif fps>=target*0.98 and scale_percent<100:
		pressure=maxi(0,pressure)+1
	else:
		pressure=0
	if pressure<=-3: rescale(scale_percent-10)
	elif pressure>=10: rescale(scale_percent+10)

func _process(_dt:float) -> void:
	if (mode!=1 and not counter) or not get_parent().hud.mode.is_empty():
		previous_us=0
		return
	var now:=Time.get_ticks_usec()
	if previous_us==0 or now-previous_us>1000000:
		previous_us=now
		elapsed=0.0
		samples=0
		pressure=0
		return
	elapsed+=(now-previous_us)*0.000001
	previous_us=now
	samples+=1
	if elapsed<0.5: return
	var fps:=samples/elapsed
	if counter:
		meter.text="%d FPS   •   %.1f мс   •   3D %d%%" % [roundi(fps),1000.0/fps,scale_percent]
		if get_parent().driving:
			var split:="остановитесь" if get_parent().truck.speed>0.03 else "готов"
			if sprint_seconds>0: split="%.2f с"%sprint_seconds
			meter.text+="\n0–100 км/ч   •   "+split
	if mode==1: adjust(fps)
	samples=0
	elapsed=0.0

func refresh(game) -> void:
	apply(game)
	save_profile()
	game.menu("video")

func page(game) -> void:
	var hud=game.hud
	hud.button("Разрешение 3D   •   "+MODES[mode],func(): mode=(mode+1)%MODES.size(); refresh(game))
	hud.button("Тени   •   "+SHADOWS[shadows],func(): shadows=(shadows+1)%SHADOWS.size(); refresh(game))
	hud.button("Дальность видимости   •   %d м"%distance,func(): distance=750 if distance==2700 else 2700; refresh(game))
	hud.button("Ограничение кадров   •   %d FPS"%limit,func(): limit=CAPS[(CAPS.find(limit)+1)%CAPS.size()]; refresh(game))
	hud.button("F3   •   Счётчик кадров   •   "+("вкл." if counter else "выкл."),func(): toggle_meter(); game.menu("video"))
	hud.paragraph("Авто подстраивает разрешение сцены под нагрузку с целью до 60 FPS. Текст и карта сохраняют чёткость. Лимит кадров не меняет скорость игры.")
	hud.button("Назад",func(): game.menu("settings"))
