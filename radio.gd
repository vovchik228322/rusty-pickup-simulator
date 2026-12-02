extends AudioStreamPlayer

var folder := ""
var tracks := PackedStringArray()
var next_index := 0

func _ready() -> void:
	folder = ProjectSettings.globalize_path("res://Music") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("Music")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		folder = ProjectSettings.globalize_path("user://Music")
		DirAccess.make_dir_recursive_absolute(folder)
	volume_db = -15
	finished.connect(play_next)
	rescan()

func rescan() -> void:
	stop()
	tracks.clear()
	next_index = 0
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() in ["ogg", "mp3", "wav"]:
			tracks.append(file)
	tracks.sort()
	play_next()

func play_next() -> void:
	for attempt in tracks.size():
		var path := folder.path_join(tracks[next_index])
		next_index = (next_index + 1) % tracks.size()
		match path.get_extension().to_lower():
			"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
			"mp3": stream = AudioStreamMP3.load_from_file(path)
			"wav": stream = AudioStreamWAV.load_from_file(path)
		if stream != null:
			if stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
			else:
				stream.set("loop",false)
			play()
			return
