extends Node
# AppState — 씬 사이에 곡 선택·연습 모드·배너 건너뛰기 같은 짧은 상태를 전달한다 (자동 로드)

var selected_song_id: String = "song-1"
var practice: bool = false
var skip_banner: bool = false
var last_result: Dictionary = {}
var from_scene: String = "title"

func select_song(song_id: String, is_practice: bool = false, skip_start_banner: bool = false) -> void:
	selected_song_id = song_id
	practice = is_practice
	skip_banner = skip_start_banner
