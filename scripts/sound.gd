extends Node
## Sound (Autoload, 전역 이름 Sound) — 담당 D(연출)
## 모든 효과음·환경음을 내는 창구. 소리 파일은 tools/make_sfx.py 로 직접 합성했다 (assets/sfx, 외부 녹음 없음).
##
##   Sound.play(name, volume_db, pitch)                        위치 없는 소리 (UI, 내 발소리, 심장 박동)
##   Sound.play_at(name, pos, volume_db, pitch, unit, max)     3D 위치 소리 (문, 괴물, 터미널)
##   Sound.attach_loop(parent, name, volume_db, unit, max)     노드에 붙어 계속 도는 3D 루프 (서버실 팬, 괴물 지지직)
##
## 게임 전체 이벤트(정제 완료, 사망, 리스폰, 탈출, 약도, 방 도감)는 GameManager 시그널을 듣고 여기서 낸다.
## 그 밖에 여기서 하는 일:
##   - 환경음 2층: 건물 험(계속) + 데이터 노이즈(정제할수록 작아짐, 화면 노이즈와 같은 값)
##   - 심장 박동: 괴물이 가까울수록 / 추격 중일수록 빠르고 크게
##   - 먼 곳의 소리: 가끔 플레이어 주변 멀리서 노크·스파크·삐걱 (괴물은 못 듣는 연출용)
## 버스: Master(리미터) ← SFX(복도 울림 리버브) / Ambient / UI

const DIR := "res://assets/sfx/"
const NAMES := [
	"step_1", "step_2", "step_3", "step_4", "flash_click",
	"door_open", "door_close", "door_creak", "door_locked", "door_slam", "gate_open",
	"term_boot", "key_beep", "error_buzz", "purify_done",
	"monster_static", "monster_step_1", "monster_step_2", "monster_screech", "monster_frozen", "monster_wake",
	"heartbeat", "death", "respawn", "win",
	"ui_chime", "quiz_ok", "quiz_no", "paper", "paper_unfold",
	"amb_hum", "amb_noise", "server_hum", "terminal_hum", "amb_knock", "amb_spark", "amb_creak", "alarm",
]
const LOOPS := ["amb_hum", "amb_noise", "server_hum", "terminal_hum", "monster_static", "alarm"]
const DISTANT := ["amb_knock", "amb_spark", "amb_creak"]

const HUM_DB := -15.0
const NOISE_MAX_DB := -9.0   # 정제 0개일 때 데이터 노이즈 층 크기
const NOISE_MIN_DB := -40.0  # 3개 모두 정제
const SHUTDOWN_WAIT := 0.2

var streams := {}
var hum: AudioStreamPlayer
var noise_layer: AudioStreamPlayer

var _heart_t := 0.0
var _event_t := 25.0
var _last_step := -1
var _ended := false
var _fade: Tween
var _closing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false   # 창 닫기는 아래 _notification 에서 소리를 정리한 뒤 처리
	_setup_buses()
	for n in NAMES:
		var s := load(DIR + n + ".wav") as AudioStreamWAV
		if s == null:
			push_warning("Sound: %s 없음" % n)
			continue
		if n in LOOPS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(round(s.get_length() * s.mix_rate))
		streams[n] = s
	hum = _ambient_player("amb_hum")
	noise_layer = _ambient_player("amb_noise")
	_start_ambience()

	GameManager.node_purified.connect(func(_i, _c): play("purify_done", -4.0))
	GameManager.player_died.connect(_on_player_died)
	GameManager.player_respawned.connect(func(_p): play("respawn", -2.0))
	GameManager.game_won.connect(_on_game_won)
	GameManager.map_picked.connect(func(): play("paper", 0.0))
	GameManager.room_entered.connect(_on_room_entered)


func _on_room_entered(_id: String, _title: String, _desc: String, first_time: bool) -> void:
	if first_time:
		play("ui_chime", -6.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _closing:
		await shutdown()
		get_tree().quit()


## 끄기 전 정리. 재생 중인 소리를 멈추고 오디오 스레드가 재생 객체를 놓아줄 시간을 준다.
## (바로 끄면 루프 소리가 남아 "resources still in use at exit" 가 찍힌다)
func shutdown() -> void:
	_closing = true
	set_process(false)
	for type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for p in get_tree().root.find_children("*", type, true, false):
			p.stop()
	get_tree().paused = true   # 그 사이 괴물·플레이어가 새 소리를 내지 않게
	await get_tree().create_timer(SHUTDOWN_WAIT).timeout


func _setup_buses() -> void:
	for b in ["SFX", "Ambient", "UI"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		# 텅 빈 콘크리트 복도 울림
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.6
		rev.damping = 0.5
		rev.spread = 0.7
		rev.predelay_msec = 35.0
		rev.dry = 1.0
		rev.wet = 0.18
		AudioServer.add_bus_effect(sfx, rev)
	if AudioServer.get_bus_effect_count(0) == 0:
		# 소리가 한꺼번에 겹쳐도 찢어지지 않게
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)


# ---------------------------------------------------------------- 재생 API

## 위치 없는 소리. pitch 가 0 이하면 0.95~1.05 사이 무작위.
func play(sound_name: String, volume_db := 0.0, pitch := -1.0, bus := "UI") -> AudioStreamPlayer:
	if _closing or not streams.has(sound_name):
		return null
	var p := AudioStreamPlayer.new()
	p.stream = streams[sound_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch if pitch > 0.0 else randf_range(0.95, 1.05)
	p.bus = bus
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


## 3D 위치 소리. unit = 이 거리(m)까지는 원래 크기, max = 이 거리 밖은 안 들림.
func play_at(sound_name: String, pos: Vector3, volume_db := 0.0, pitch := -1.0,
		unit := 4.0, max_dist := 40.0) -> AudioStreamPlayer3D:
	var scene := get_tree().current_scene
	if _closing or not streams.has(sound_name) or scene == null:
		return null
	var p := _make_3d(sound_name, volume_db, unit, max_dist)
	p.pitch_scale = pitch if pitch > 0.0 else randf_range(0.95, 1.05)
	scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


## parent 에 붙어 계속 도는 3D 루프. 돌려받은 플레이어로 크기·멈춤을 조절한다.
func attach_loop(parent: Node3D, sound_name: String, volume_db := 0.0,
		unit := 3.0, max_dist := 25.0, height := 1.2) -> AudioStreamPlayer3D:
	if _closing or not streams.has(sound_name):
		return null
	var p := _make_3d(sound_name, volume_db, unit, max_dist)
	p.name = "Loop_" + sound_name
	p.position = Vector3(0, height, 0)
	parent.add_child(p)
	p.play(randf() * p.stream.get_length())  # 같은 루프 여러 개가 똑같이 겹치지 않게
	return p


func _make_3d(sound_name: String, volume_db: float, unit: float, max_dist: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[sound_name]
	p.volume_db = volume_db
	p.unit_size = unit
	p.max_distance = max_dist
	p.attenuation_filter_cutoff_hz = 6000.0   # 멀수록 먹먹하게
	p.attenuation_filter_db = -18.0
	p.bus = "SFX"
	return p


## 내 발소리: 같은 소리가 연달아 나지 않게 4개 중 무작위.
func play_step(sprinting: bool) -> void:
	var i := randi() % 4
	if i == _last_step:
		i = (i + 1) % 4
	_last_step = i
	play("step_%d" % (i + 1), -4.0 if sprinting else -8.0, randf_range(0.92, 1.08), "SFX")


# ---------------------------------------------------------------- 환경음

func _ambient_player(sound_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = streams.get(sound_name)
	p.bus = "Ambient"
	add_child(p)
	return p


func _start_ambience() -> void:
	_ended = false
	if _fade:
		_fade.kill()
	hum.volume_db = HUM_DB
	noise_layer.volume_db = NOISE_MAX_DB
	if hum.stream and not hum.playing:
		hum.play()
	if noise_layer.stream and not noise_layer.playing:
		noise_layer.play()


func _on_player_died() -> void:
	play("death", -2.0, 1.0)


func _on_game_won() -> void:
	_ended = true
	_fade = create_tween().set_parallel()
	_fade.tween_property(hum, "volume_db", -60.0, 2.5)
	_fade.tween_property(noise_layer, "volume_db", -60.0, 1.0)
	play("win", -6.0, 1.0)


func _process(delta: float) -> void:
	# 다시 하기(R)로 씬이 새로 열리면 환경음을 다시 켠다
	if _ended and not GameManager.has_won:
		_start_ambience()
	if _ended:
		return
	# 데이터 노이즈 층 = 화면 노이즈와 같은 값. 정제할수록 조용해진다.
	var target := lerpf(NOISE_MIN_DB, NOISE_MAX_DB, GameManager.noise_level())
	noise_layer.volume_db = move_toward(noise_layer.volume_db, target, delta * 6.0)
	_update_heartbeat(delta)
	_update_distant(delta)


## 괴물과 가까울수록 빠르고 크게 뛰는 심장. 0 = 안 들림, 1 = 바로 옆.
func threat() -> float:
	var m := GameManager.monster
	var p := GameManager.player
	if not is_instance_valid(m) or not is_instance_valid(p) or not m.visible \
			or GameManager.is_dead or GameManager.has_won:
		return 0.0
	var d := m.global_position.distance_to(p.global_position)
	var k := clampf(1.0 - (d - 4.0) / 22.0, 0.0, 1.0)
	if m.has_method("is_chasing") and m.is_chasing():
		k = maxf(k, 0.55)
	return k


func _update_heartbeat(delta: float) -> void:
	_heart_t -= delta
	var k := threat()
	if k < 0.05 or _heart_t > 0.0:
		return
	play("heartbeat", linear_to_db(lerpf(0.3, 1.0, k)) - 3.0, lerpf(0.92, 1.08, k))
	_heart_t = lerpf(1.15, 0.42, k)


func _update_distant(delta: float) -> void:
	_event_t -= delta
	if _event_t > 0.0:
		return
	_event_t = randf_range(22.0, 45.0)
	var p := GameManager.player
	if not is_instance_valid(p) or GameManager.is_dead:
		return
	var a := randf() * TAU
	var pos := p.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(12.0, 22.0) + Vector3.UP * 1.5
	play_at(DISTANT[randi() % DISTANT.size()], pos, -4.0, randf_range(0.85, 1.05), 6.0, 50.0)
