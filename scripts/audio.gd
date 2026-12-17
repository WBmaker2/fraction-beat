extends Node
# Audio — BGM(타이틀·곡 선택 배경 음악)·효과음 풀·첫 입력 오디오 언락 (자동 로드)
# 선행 프로젝트 fraction-gems/scripts/audio.gd의 효과음 풀·버스 패턴을 재사용하고,
# 웹 자동재생 정책을 위해 첫 사용자 입력에서 오디오를 언락한다.

const TITLE_MUSIC := "res://sounds/title_theme.ogg"

var num_players = 14
var bus = &"SFX"

var available = []
var queue = []
var active_sounds = {}

var _music_player: AudioStreamPlayer = null
var _pending_music := ""
var _unlocked := false
var _music_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(&"SFX")
	_ensure_bus(&"Music")
	for i in num_players:
		var p := AudioStreamPlayer.new()
		add_child(p)
		available.append(p)
		p.volume_db = -10.0
		p.finished.connect(_on_stream_finished.bind(p))
		p.bus = bus
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "AmbientMusic"
	_music_player.bus = &"Music"
	_music_player.volume_db = -10.0
	add_child(_music_player)

func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")

func _input(event: InputEvent) -> void:
	if _unlocked:
		return
	var pressed := false
	if event is InputEventMouseButton and event.pressed:
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		pressed = true
	if pressed:
		unlock()

## 첫 사용자 입력에서 호출된다. 대기 중인 배경 음악이 있으면 재생을 시작한다.
func unlock() -> void:
	if _unlocked:
		return
	_unlocked = true
	if not _pending_music.is_empty():
		_start_music(_pending_music)

func is_unlocked() -> bool:
	return _unlocked

## 타이틀·곡 선택 배경 음악 (부드럽게 루프). 같은 곡이 이미 재생 중이면 유지한다.
func play_music(path: String = TITLE_MUSIC) -> void:
	_pending_music = path
	if not _unlocked:
		return
	if _music_player.playing and _music_player.has_meta("music_path") and str(_music_player.get_meta("music_path")) == path:
		return
	_start_music(path)

func _start_music(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: Resource = load(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music_player.stream = stream
	_music_player.set_meta("music_path", path)
	_music_player.volume_db = -18.0
	_music_player.play()
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -9.0, 0.8)

func stop_music(fade: float = 0.4) -> void:
	_pending_music = ""
	if _music_player == null or not _music_player.playing:
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if fade <= 0.0:
		_music_player.stop()
		return
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -50.0, fade)
	_music_tween.tween_callback(_music_player.stop)

func _on_stream_finished(player) -> void:
	for path in active_sounds.keys():
		if active_sounds[path].has(player):
			active_sounds[path].erase(player)
			if active_sounds[path].is_empty():
				active_sounds.erase(path)
			break
	available.append(player)

func play(sound_path: String, allow_overlap: bool = false, pitch: float = 1.0, volume: float = 1.0, bus_override: String = "") -> void:
	if not _unlocked:
		# 첫 입력 전에는 소리를 큐에 쌓지 않는다 (판정 소리 지연 방지)
		_unlocked = true
	if allow_overlap:
		queue.append({"path": sound_path, "overlap": true, "pitch": pitch, "volume": volume, "bus": bus_override})
	else:
		if not active_sounds.has(sound_path) and not _is_in_queue(sound_path):
			queue.append({"path": sound_path, "overlap": false, "pitch": pitch, "volume": volume, "bus": bus_override})

func _is_in_queue(sound_path: String) -> bool:
	for item in queue:
		if item["path"] == sound_path:
			return true
	return false

func _process(_delta: float) -> void:
	if not queue.is_empty() and not available.is_empty():
		var data: Dictionary = queue.pop_front()
		var sound_path: String = data["path"]
		if not ResourceLoader.exists(sound_path):
			return
		var player: AudioStreamPlayer = available.pop_front()
		if not data["overlap"]:
			if not active_sounds.has(sound_path):
				active_sounds[sound_path] = []
			active_sounds[sound_path].append(player)
		player.stream = load(sound_path)
		player.pitch_scale = float(data["pitch"])
		player.bus = StringName(data["bus"]) if not str(data.get("bus", "")).is_empty() else bus
		player.volume_db = linear_to_db(float(data["volume"]))
		player.play()

func clear_queue() -> void:
	queue.clear()

# Utility for decibels
func linear_to_db(linear: float) -> float:
	if linear > 0.0:
		return 20.0 * log(linear) / log(10.0)
	return -80.0
