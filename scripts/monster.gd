extends CharacterBody3D
## 글리치 괴물 (담당 B). 모습은 글리치 교수 모델(monster_model.gd)
##
## 기획안 규칙(4p, 7p):
##   - 터미널 정제 중 발생한 소음을 듣고 일정 거리까지 접근한다.
##   - 빛을 비추면 멈추고, 빛을 끄면 빠르게 접근한다.
## 기획안 6p: 첫 노드 정제 전(도입 구간)에는 등장하지 않는다 → DORMANT.
## 뼈대에서 정한 규칙(9p "괴물 접촉 결과" 제안): 접촉 = 즉사, 체력·탄약 없음.
##
## 상태기계
##   DORMANT     비활성 (노드 1 정제 전)
##   IDLE        3층 복도를 순찰 (level.patrol_points() 사이를 무작위로 오간다)
##   INVESTIGATE 들린 소음 위치로 이동
##   CHASE       플레이어 위치(마지막으로 본/들은)로 빠르게 이동
##   FROZEN      손전등 빛에 비춰져 정지. 빛이 꺼지면 CHASE로.

signal state_changed(state_name: String)

enum State { DORMANT, IDLE, INVESTIGATE, CHASE, FROZEN }

@export var investigate_speed := 2.2
@export var chase_speed := 4.2
@export var hearing_range := 30.0        # loudness 1.0 소음이 들리는 최대 거리 (loudness에 비례)
@export var alarm_distance := 12.0       # 이 거리 안의 큰 소음(>=0.9)은 바로 추격
@export var sight_range := 14.0
@export var sight_fov_deg := 70.0        # 정면 기준 반각
@export var lose_sight_time := 4.0
@export var kill_distance := 1.2
@export var respawn_min_distance := 25.0 # 리스폰 때 플레이어에게서 이만큼은 떨어진 순찰점에서 나온다
@export var activate_after_nodes := 1    # 이 개수 이상 정제되면 활성화
@export_group("마지막 구간 (노드 3개 정제 후)")
@export var final_chase_speed := 5.0     # 플레이어 달리기 6.0 보다는 느리다
@export var final_investigate_speed := 3.2
@export var final_hearing_range := 42.0

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D = $Model

var state: State = State.DORMANT
var spawn_position: Vector3

var _last_known := Vector3.ZERO
var _since_seen := 999.0
var _idle_timer := 0.0
var _patrol_i := -1                 # 지금 향하는 순찰점
var _stuck := 0.0                   # 가려는데 못 움직인 시간
var enraged := false                # 노드 3개 정제 후: 더 빠르고 귀가 밝다
var _static: AudioStreamPlayer3D   # 몸에서 계속 나는 지지직 (가까워지면 들린다)
var _step_accum := 0.0
var _last_screech := -10000
var _last_zap := -10000
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

const STUCK_TIME := 2.0             # 이만큼 막혀 있으면 포기하고 다른 곳으로

const STATE_COLORS := {
	State.DORMANT: Color(0.2, 0.2, 0.2),
	State.IDLE: Color(0.5, 0.1, 0.6),
	State.INVESTIGATE: Color(1.0, 0.5, 0.1),
	State.CHASE: Color(1.0, 0.05, 0.1),
	State.FROZEN: Color(0.6, 0.9, 1.0),
}


func _ready() -> void:
	spawn_position = global_position
	# 기본값 15도면 문틀에 거의 정면으로 닿았을 때 미끄러지지 못하고 그 자리에 영영 멈춘다
	wall_min_slide_angle = 0.0
	GameManager.register_monster(self)
	GameManager.noise_emitted.connect(_on_noise)
	GameManager.node_purified.connect(_on_node_purified)
	GameManager.player_respawned.connect(func(_pos): reset())
	_static = Sound.attach_loop(self, "monster_static", -10.0, 3.0, 30.0, 1.6)
	_apply_state_visuals()


func reset() -> void:
	spawn_position = _pick_respawn()
	global_position = spawn_position
	velocity = Vector3.ZERO
	model.rotation.x = 0.0
	_since_seen = 999.0
	_last_known = spawn_position
	agent.target_position = spawn_position  # 이전 추격 목표를 잊는다
	_idle_timer = 2.0                        # 리스폰 직후 잠시 대기
	_stuck = 0.0
	if GameManager.purified_count >= activate_after_nodes:
		_change_state(State.IDLE)
	else:
		_change_state(State.DORMANT)


# ---------------------------------------------------------------- 이벤트

func _on_node_purified(_index: int, count: int) -> void:
	if state == State.DORMANT and count >= activate_after_nodes:
		_change_state(State.IDLE)
		# 첫 등장: 정제 소음이 난 쪽(플레이어 위치)으로 조사하러 간다.
		if GameManager.player:
			_investigate(GameManager.player.global_position)
	if count >= GameManager.TOTAL_NODES and not enraged:
		_enrage()


## 플레이테스트 #16: 3개 정제 후 괴물 변화가 적다 → 빨라지고, 귀가 밝아지고, 바로 플레이어 쪽으로 온다.
## 빛에 굳는 약점은 그대로다.
func _enrage() -> void:
	enraged = true
	chase_speed = final_chase_speed
	investigate_speed = final_investigate_speed
	hearing_range = final_hearing_range
	Sound.play_at("monster_wake", global_position + Vector3.UP * 1.7, 4.0, 0.8, 10.0, 120.0)
	if GameManager.player and (state == State.IDLE or state == State.INVESTIGATE):
		_investigate(GameManager.player.global_position)
	_apply_state_visuals()


## 사망 연출: 플레이어를 향해 몸을 숙여 얼굴을 들이민다. 얼굴의 월드 위치를 돌려준다.
func lunge_at(target: Node3D) -> Vector3:
	var flat := target.global_position - global_position
	flat.y = 0.0
	if flat.length() > 0.05:
		look_at(global_position + flat, Vector3.UP)
	model.rotation.x = -asin(clampf((flat.length() - 0.75) / 2.0, 0.0, 0.5))
	model.set_state_look(STATE_COLORS[State.CHASE], 1.0, false, true)
	return model.face_position()


func _on_noise(pos: Vector3, loudness: float) -> void:
	if state == State.DORMANT or state == State.FROZEN or GameManager.is_dead:
		return
	var dist := global_position.distance_to(pos)
	if dist > loudness * hearing_range:
		return
	if loudness >= 0.9 and dist <= alarm_distance:
		_last_known = pos
		_change_state(State.CHASE)
	elif state != State.CHASE:
		_investigate(pos)


func _investigate(pos: Vector3) -> void:
	_last_known = pos
	agent.target_position = pos
	_change_state(State.INVESTIGATE)


# ---------------------------------------------------------------- 순찰

func _patrol_points() -> Array[Vector3]:
	if GameManager.level:
		return GameManager.level.patrol_points()
	return [spawn_position]


## 다음 순찰점: 방금 있던 곳을 뺀 나머지 중 무작위. 한 길목에 눌러앉지 않게 한다.
func _next_patrol() -> void:
	var points := _patrol_points()
	var i := randi() % points.size()
	if i == _patrol_i:
		i = (i + 1) % points.size()
	_patrol_i = i
	agent.target_position = points[i] + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-1.0, 1.0))


## 리스폰 자리: 플레이어가 다시 시작하는 곳에서 먼 순찰점. 길목에서 바로 또 잡히지 않게 한다.
## 마지막 구간에서는 그중 가장 가까운 곳 (죽는 편이 탈출에 유리해지지 않게).
func _pick_respawn() -> Vector3:
	if GameManager.purified_count < activate_after_nodes:
		return spawn_position
	var from := GameManager.checkpoint_position
	var points := _patrol_points()
	points.sort_custom(func(a, b): return a.distance_to(from) < b.distance_to(from))
	var far := points.filter(func(p): return p.distance_to(from) >= respawn_min_distance)
	if far.is_empty():
		return points[-1]
	return far[0] if enraged else far.pick_random()


# ---------------------------------------------------------------- 메인 루프

func _physics_process(delta: float) -> void:
	var player := GameManager.player
	if state == State.DORMANT or player == null or GameManager.is_dead or GameManager.has_won:
		velocity = Vector3.ZERO
		return

	# 1) 빛 반응: 어떤 상태든 비추면 멈춤. 빛이 꺼지면 즉시 추격.
	var lit: bool = player.is_lighting(global_position + Vector3.UP * 1.0)
	if lit and state != State.FROZEN:
		_change_state(State.FROZEN)
	elif not lit and state == State.FROZEN:
		_last_known = player.global_position
		_change_state(State.CHASE)

	# 2) 시야
	if state != State.FROZEN and _can_see(player):
		_since_seen = 0.0
		_last_known = player.global_position
		if state != State.CHASE:
			_change_state(State.CHASE)
	else:
		_since_seen += delta

	# 3) 상태별 이동 목표와 속도
	var speed := 0.0
	match state:
		State.FROZEN:
			speed = 0.0
		State.CHASE:
			agent.target_position = _last_known
			speed = chase_speed
			if _since_seen > lose_sight_time and (_arrived() or _stuck > STUCK_TIME):
				_change_state(State.IDLE)
		State.INVESTIGATE:
			speed = investigate_speed
			if _arrived() or _stuck > STUCK_TIME:
				_change_state(State.IDLE)
		State.IDLE:
			speed = investigate_speed * 0.7
			_idle_timer -= delta
			if (_arrived() and _idle_timer <= 0.0) or _stuck > STUCK_TIME:
				_idle_timer = randf_range(2.0, 4.0)
				_stuck = 0.0
				_next_patrol()

	_move(speed, delta)
	var blocked := speed > 0.0 and not _arrived() and get_real_velocity().length() < 0.1
	_stuck = _stuck + delta if blocked else 0.0

	# 4) 접촉 = 즉사
	if state != State.FROZEN and global_position.distance_to(player.global_position) < kill_distance:
		GameManager.kill_player()


func _arrived() -> bool:
	var to_target := agent.target_position - global_position
	to_target.y = 0.0
	return to_target.length() < 1.0


func _move(speed: float, delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if speed <= 0.0 or _arrived():
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var next := agent.get_next_path_position()
	if agent.is_navigation_finished() or agent.get_current_navigation_path().is_empty():
		# 경로가 없음(네비메시가 아직 베이크되지 않았거나 도달 불가) → 목표로 직진 (임시 대처)
		next = agent.target_position
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() <= 0.0001:
		# 경로 점이 제자리면(원점/높이 오프셋 문제 등) 목표로 직진
		dir = agent.target_position - global_position
		dir.y = 0.0
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		look_at(global_position + dir, Vector3.UP)
	move_and_slide()
	_update_footsteps(delta)


## 무거운 발소리. 추격 중엔 더 크게. 플레이어가 소리로 괴물 위치를 짐작할 수 있다.
func _update_footsteps(delta: float) -> void:
	_step_accum += Vector2(velocity.x, velocity.z).length() * delta
	if _step_accum < 2.0:
		return
	_step_accum = 0.0
	var loud := 1.0 if state == State.CHASE else -4.0
	Sound.play_at("monster_step_%d" % (randi() % 2 + 1), global_position, loud, randf_range(0.88, 1.05), 4.0, 34.0)


func is_chasing() -> bool:
	return state == State.CHASE


## 문을 밀어젖힐지. 순찰 중에는 앞을 지나치기만 하는 문은 두고, 길이 그 문(a~b)을 지날 때만 연다.
## 추격·조사 중에는 가까운 문을 모두 밀어젖힌다.
func wants_door(a: Vector3, b: Vector3) -> bool:
	if state != State.IDLE:
		return true
	var path := agent.get_current_navigation_path()
	var prev := Vector2(global_position.x, global_position.z)
	for i in range(agent.get_current_navigation_path_index(), path.size()):
		var next := Vector2(path[i].x, path[i].z)
		if Geometry2D.segment_intersects_segment(prev, next, Vector2(a.x, a.z), Vector2(b.x, b.z)) != null:
			return true
		prev = next
	return false


func _can_see(player: Node3D) -> bool:
	var eye := global_position + Vector3.UP * 1.6
	var target: Vector3 = player.eye_position()
	var to_target := target - eye
	var dist := to_target.length()
	if dist > sight_range or dist < 0.001:
		return false
	var forward := -global_transform.basis.z
	if rad_to_deg(forward.angle_to(to_target / dist)) > sight_fov_deg:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, target)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == player


# ---------------------------------------------------------------- 상태 전환

func _change_state(new_state: State) -> void:
	if state == new_state:
		return
	var old := state
	state = new_state
	_stuck = 0.0
	_apply_state_visuals()
	state_changed.emit(State.keys()[state])
	_play_state_sound(old)


## 상태가 바뀔 때 소리. 손전등을 깜빡여도 비명이 연달아 나지 않게 쿨다운을 둔다.
func _play_state_sound(old: State) -> void:
	var now := Time.get_ticks_msec()
	var head := global_position + Vector3.UP * 1.7
	match state:
		State.IDLE:
			if old == State.DORMANT and GameManager.purified_count > 0:
				Sound.play_at("monster_wake", head, 2.0, 1.0, 8.0, 80.0)  # 첫 등장: 건물 어디서든 들린다
		State.CHASE:
			if now - _last_screech > 4000:
				_last_screech = now
				Sound.play_at("monster_screech", head, -2.0, -1.0, 6.0, 60.0)
		State.FROZEN:
			if now - _last_zap > 1200:
				_last_zap = now
				Sound.play_at("monster_frozen", head, -2.0, -1.0, 4.0, 30.0)


func _apply_state_visuals() -> void:
	visible = state != State.DORMANT
	# 얼굴 노이즈 색 = 상태 색. 빛에 굳거나 추격할 때 더 심하게 찢어진다.
	var c: Color = STATE_COLORS[state]
	var glitch := {State.IDLE: 0.25, State.INVESTIGATE: 0.45, State.CHASE: 0.8, State.FROZEN: 1.0}.get(state, 0.2) as float
	if enraged:
		glitch = maxf(glitch, 0.65)
	model.set_state_look(c, glitch, state == State.FROZEN, state == State.CHASE)
	# 몸의 지지직 소리도 상태를 따른다 (추격·빛에 굳음일 때 크고 높게)
	if _static:
		if state == State.DORMANT:
			_static.stop()
		else:
			_static.volume_db = {State.IDLE: -10.0, State.INVESTIGATE: -6.0, State.CHASE: 0.0, State.FROZEN: -3.0}.get(state, -10.0) as float
			_static.pitch_scale = {State.CHASE: 1.15, State.FROZEN: 1.4}.get(state, 1.0) as float
			if not _static.playing:
				_static.play()
