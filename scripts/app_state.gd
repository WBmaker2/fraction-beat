extends Node
# AppState — 씬 사이에 곡 선택·모드·배너 건너뛰기 같은 짧은 상태를 전달한다 (자동 로드)
# mode: "normal" | "practice" | "challenge" (practice 불리언은 하위 호환용으로 mode == "practice"와 동기화)
# custom_song: 오늘의 박자·악보 공방처럼 songs.json에 없는 곡 Dictionary. origin: "daily" | "compose" | "".

var selected_song_id: String = "song-1"
var practice: bool = false
var mode: String = "normal"
var skip_banner: bool = false
var custom_song: Dictionary = {}
var origin: String = ""
var compose_reopen_id: String = ""   # 악보 공방에서 연주를 마치고 돌아오면 다시 열 악보 id
var last_result: Dictionary = {}
var from_scene: String = "title"

func _normalize_mode(p_mode: String, is_practice: bool) -> String:
	var m := p_mode
	if m.is_empty():
		m = "practice" if is_practice else "normal"
	if m != "practice" and m != "challenge":
		m = "normal"
	return m

func select_song(song_id: String, is_practice: bool = false, skip_start_banner: bool = false, p_mode: String = "") -> void:
	selected_song_id = song_id
	mode = _normalize_mode(p_mode, is_practice)
	practice = mode == "practice"
	skip_banner = skip_start_banner
	custom_song = {}
	origin = ""

func select_custom_song(song: Dictionary, p_mode: String = "practice", p_origin: String = "compose", skip_start_banner: bool = false) -> void:
	custom_song = song.duplicate(true)
	selected_song_id = str(song.get("id", "custom"))
	mode = _normalize_mode(p_mode, p_mode == "practice")
	practice = mode == "practice"
	origin = p_origin
	skip_banner = skip_start_banner

func clear_custom() -> void:
	custom_song = {}
	origin = ""

func mode_label() -> String:
	match mode:
		"practice":
			return "연습 모드"
		"challenge":
			return "도전 모드"
		_:
			return "일반 모드"
