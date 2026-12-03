extends Node
## 자동 스모크 테스트
## 실행:  godot --path . res://scenes/smoke_test.tscn
## 손으로 플레이하지 않고 GameManager API로 전체 루프를 빠르게 돌려 깨진 곳을 찾는다.
##   노드 3개 정제 → 문 3개 개방 → 괴물 활성화 → 빛에 정지 → 빛 끄면 추격 → 접촉 사망 → 리스폰 → 탈출
## 종료 코드 0 = PASS, 1 = FAIL. 콘솔에 항목별 결과를 찍는다.

const Level := preload("res://scripts/level_builder.gd")

var _lines: Array[String] = []
var _failed := false


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout  # 레벨 생성 + 네비메시 베이크 대기
	await _run()
	print("")
	print("SMOKE RESULT: ", "FAIL" if _failed else "PASS")
	for l in _lines:
		print("  ", l)
	await Sound.shutdown()
	get_tree().quit(1 if _failed else 0)


func _check(cond: bool, msg: String) -> void:
	_lines.append(("[OK]   " if cond else "[FAIL] ") + msg)
	if not cond:
		_failed = true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	var player := GameManager.player
	var monster := GameManager.monster
	_check(player != null, "플레이어 등록")
	_check(monster != null, "괴물 등록")
	if player == null or monster == null:
		return

	# 테스트 중 실제 마우스가 움직여 시선이 돌아가면 빛 판정이 흔들린다 → 마우스 시선 끔
	player.mouse_sensitivity = 0.0

	var minigame := get_tree().root.find_child("Minigame", true, false)
	_check(minigame != null, "미니게임 UI 존재")

	var terminals := get_tree().get_nodes_in_group("terminals")
	terminals.sort_custom(func(a, b): return a.node_index < b.node_index)
	_check(terminals.size() == GameManager.TOTAL_NODES, "터미널 %d개 배치" % GameManager.TOTAL_NODES)

	var doors := get_tree().get_nodes_in_group("doors")
	_check(doors.size() == 1 and doors[0].required_nodes == GameManager.TOTAL_NODES, "메인 게이트(탈출 엘리베이터) 배치")

	_check(monster.state == monster.State.DORMANT, "시작 시 괴물 비활성(DORMANT)")
	_check(player.flashlight_on, "시작 시 손전등 켜짐")

	# ---- 사운드: 파일 로드, 버스, 환경음, 위치 루프
	_check(Sound.streams.size() == Sound.NAMES.size(), "효과음 %d / %d개 로드" % [Sound.streams.size(), Sound.NAMES.size()])
	var loops_ok := true
	for n in Sound.LOOPS:
		loops_ok = loops_ok and Sound.streams.has(n) and Sound.streams[n].loop_mode == AudioStreamWAV.LOOP_FORWARD
	_check(loops_ok, "환경음·괴물 소리 루프 설정")
	_check(AudioServer.get_bus_index("SFX") != -1 and AudioServer.get_bus_index("Ambient") != -1 		and AudioServer.get_bus_index("UI") != -1, "오디오 버스 SFX / Ambient / UI")
	_check(Sound.hum.playing and Sound.noise_layer.playing, "환경음(건물 험 + 데이터 노이즈) 재생 중")
	var hums_ok := true
	for t in terminals:
		var h = t.get_node_or_null("Loop_terminal_hum")
		hums_ok = hums_ok and h != null and h.playing
	_check(hums_ok, "정제 전 터미널마다 웅웅 소리")
	var server_hum := get_tree().root.find_child("ServerRoomHum", true, false)
	_check(server_hum != null and server_hum.get_child(0).playing, "ML303 서버실 팬 소리")
	_check(monster._static != null and not monster._static.playing, "비활성 괴물은 소리 없음")

	# ---- 계단실에서 시작 → 로비 문 열기
	_check(player.global_position.distance_to(Level.START_POS) < 0.5, "계단실 시작 위치")
	var start_doors := get_tree().get_nodes_in_group("start_door")
	_check(start_doors.size() == 1, "로비 문 배치")
	if start_doors.size() == 1:
		var sd = start_doors[0]
		# 테스트 중 실제 마우스가 움직여도 결과가 같도록 시작 방향(+x)을 다시 맞춘다
		player.rotation = Vector3(0, Level.START_YAW, 0)
		player.head.rotation = Vector3.ZERO
		# 레이캐스트 → 상호작용 대상 갱신은 물리 프레임 순서에 따라 한두 프레임 늦을 수 있다
		for i in 10:
			await _frames(1)
			if player._current_target == sd:
				break
		_check(player._current_target == sd and sd.can_interact(), "시작 시 로비 문을 보고 있고 열 수 있음")
		player._try_interact()
		await get_tree().create_timer(1.4).timeout
		_check(sd.is_open and not sd.can_interact(), "E로 로비 문 열림")

	# ---- 학습: 3층 약도 쪽지 → [M] 약도
	var hud := get_tree().root.find_child("HUD", true, false)
	var notes := get_tree().get_nodes_in_group("map_note")
	_check(notes.size() == 1 and notes[0].can_interact(), "계단실에 3층 약도 쪽지")
	if notes.size() == 1:
		notes[0].interact(player)
		await _frames(2)
	_check(GameManager.has_map, "쪽지를 주우면 약도 획득")
	hud.toggle_map()
	await _frames(2)
	_check(hud.map.visible and hud.map.room_at(hud.map._to_px(Vector2(40.6, -5.0))) == "ML303", "[M] 약도가 열리고 실제 방 위치를 그림 (ML303)")
	_check(hud.map.shown_nodes().is_empty() and hud.map.shows_label("ML303"), "약도에 방 이름은 있고 노드 위치는 없음")
	var clue_ids: Array = hud.map.NODE_CLUES.keys()
	var node_ids := terminals.map(func(t): return t.node_index)
	_check(clue_ids == node_ids, "노드마다 수수께끼 단서 1개 (%s)" % [clue_ids])
	hud.toggle_map()
	await _frames(1)
	_check(not hud.map.visible, "[M] 약도 닫힘")

	# ---- 노드 3개 순서대로 정제
	for t in terminals:
		var idx: int = t.node_index
		# 터미널 화면 앞 1.5m
		player.global_position = t.global_position + (-t.global_transform.basis.z) * 1.5 + Vector3.UP * 0.1
		await _frames(2)
		_check(t.can_interact(), "노드 %d 상호작용 가능" % idx)
		t.interact(player)
		await _frames(1)
		_check(GameManager.in_minigame and minigame.visible, "노드 %d 미니게임 시작" % idx)
		_check(player.input_locked and not player.flashlight_on, "노드 %d 정제 중 입력 잠금·손전등 꺼짐" % idx)

		# 정답 입력
		if t.mode == t.Mode.PATTERN:
			minigame._pattern_hidden = true
		var answer: Array = minigame._target.duplicate()
		# 일부러 한 번 틀려서 오답 처리도 지나가게 한다.
		# SEQUENCE는 첫 비트가 틀리면 즉시 오답, PATTERN은 4비트를 다 넣어야 대조한다.
		minigame._on_bit(1 - answer[0])
		if t.mode == t.Mode.PATTERN:
			for k in range(1, answer.size()):
				minigame._on_bit(answer[k])
		_check(minigame._mistakes == 1, "노드 %d 오답 처리" % idx)
		if t.mode == t.Mode.PATTERN:
			minigame._pattern_hidden = true
		for b in answer:
			minigame._on_bit(b)
		await get_tree().create_timer(1.0).timeout  # _resolve 0.7s

		_check(t.purified, "노드 %d 정제 완료" % idx)
		_check(GameManager.purified_count == idx, "정제 카운트 == %d" % idx)
		_check(not GameManager.in_minigame and not minigame.visible, "노드 %d 미니게임 닫힘" % idx)
		_check(not player.input_locked, "노드 %d 이후 입력 잠금 해제" % idx)
		for d in doors:
			var should_open: bool = d.required_nodes <= idx
			_check(d.is_open == should_open, "노드 %d 이후 문(필요 %d) 열림=%s" % [idx, d.required_nodes, should_open])
		if idx == 1:
			_check(monster.state != monster.State.DORMANT and monster.visible, "노드 1 이후 괴물 활성화")
			_check(monster._static.playing, "괴물 활성화 후 지지직 소리")
	var hums_off := true
	for t in terminals:
		hums_off = hums_off and not t.get_node("Loop_terminal_hum").playing
	_check(hums_off, "정제한 터미널은 웅웅 소리 멈춤")

	# ---- 마지막 구간: 비상등·경보음, 괴물 강화
	var finale := get_tree().root.find_child("Finale", true, false)
	_check(finale != null and finale.active and finale._lights.size() > 10 and finale._exit_lights.size() > 0, "3개 정제 후 비상등 연출 시작")
	_check(finale.alarm != null and finale.alarm.playing, "비상 경보음 재생")
	_check(monster.enraged and monster.chase_speed > 4.2 and monster.chase_speed < player.sprint_speed,
		"괴물 강화 (추격 %.1f, 달리기 %.1f 보다 느림)" % [monster.chase_speed, player.sprint_speed])
	await get_tree().create_timer(finale.BLACKOUT_TIME + 0.4).timeout
	_check(finale._lights[0].light_energy > 0.2 and finale._lights[0].light_color == finale.EMERGENCY, "정전 뒤 비상등이 켜짐")
	_check(hud.map.shown_nodes().size() == GameManager.TOTAL_NODES, "정제한 노드는 약도에 표시")
	_check(not hud._debug.visible, "개발용 괴물 상태 글자 숨김")

	# ---- 학습: 방 도감 (노드가 있는 방에 들어갔으니 기록돼 있어야 한다)
	_check(GameManager.room_total >= 19, "방 도감 대상 %d개" % GameManager.room_total)
	_check(GameManager.visited.has("ML303") and GameManager.visited.has("ML314") and GameManager.visited.has("ML315"),
		"들어간 방이 방 도감에 기록 (%s)" % [GameManager.visited.keys()])

	# ---- 방 문: 열기·닫기 / 잠긴 문 / 괴물이 밀어 열기
	var room_doors := get_tree().get_nodes_in_group("room_doors")
	var open_doors := room_doors.filter(func(d): return not d.locked)
	var locked_doors := room_doors.filter(func(d): return d.locked)
	_check(open_doors.size() == 23 and locked_doors.size() == 3, "방 문 배치 (열리는 문 %d / 잠긴 문 %d)" % [open_doors.size(), locked_doors.size()])
	if open_doors.size() >= 2:
		var rd = open_doors[0]
		rd.interact(player)
		await get_tree().create_timer(0.8).timeout
		_check(rd.is_open and absf(rd.rotation.y - rd._closed_rot) > 1.4, "E로 방 문 열림 (방 안쪽으로 회전)")
		rd.interact(player)
		await get_tree().create_timer(0.8).timeout
		_check(not rd.is_open and absf(rd.rotation.y - rd._closed_rot) < 0.05, "E로 방 문 닫힘")
		if locked_doors.size() > 0:
			var ld = locked_doors[0]
			ld.interact(player)
			await get_tree().create_timer(0.3).timeout
			_check(not ld.is_open, "잠긴 문은 열리지 않음")
		var bash = open_doors[1]
		var back: Vector3 = monster.global_position
		var outside: Vector3 = bash.global_transform * Vector3(bash.width * 0.5, 0.1, 0.6)
		if absf(outside.z) > absf(bash.global_position.z):   # 문의 앞뒤는 문마다 달라서 복도 쪽을 고른다
			outside = bash.global_transform * Vector3(bash.width * 0.5, 0.1, -0.6)
		var inside: Vector3 = bash.global_position * 2.0 - outside
		monster.global_position = outside
		monster._change_state(monster.State.IDLE)
		monster._idle_timer = 99.0
		monster.agent.target_position = outside + Vector3(6.0, 0.0, 0.0)
		await _frames(3)
		_check(not bash.is_open, "순찰하며 지나치는 문은 열지 않음")
		monster.global_position = outside
		monster.agent.target_position = Vector3(outside.x, 0.1, inside.z + signf(inside.z) * 1.5)
		await _frames(3)
		_check(bash.is_open, "순찰 길이 문을 지나면 연다")
		bash._set_open(false, 0.0)
		monster.global_position = outside
		monster._investigate(outside + Vector3(6.0, 0.0, 0.0))
		await _frames(3)
		_check(bash.is_open, "소리를 조사하는 괴물은 닫힌 문을 밀어젖힘")
		monster.global_position = back
		await _frames(2)

	# ---- 모든 방: 열린 문 뒤에 숨을 자리가 있고, 문으로 들어오는 괴물 눈에 보이지 않는지
	await _check_hiding(open_doors.filter(func(d): return d.width > 1.4))   # EPS·TPS 창고는 문을 닫고 숨는다

	# ---- 랩실 담당 교수님 표시, 화장실 구조
	var titles := {}
	for r in GameManager.level.map_data().rooms:
		titles[r.id] = r.title
	for want in [["ML301", "김재윤"], ["ML302", "김진형"], ["ML305", "우지영"], ["ML307", "조정기"], ["ML316", "우지영"]]:
		_check(titles[want[0]].contains(want[1] + " 교수 LAB실"), "방 안내에 담당 교수님: %s" % titles[want[0]])
	_check(titles["ML305"].ends_with("LAB실 2"), "ML305 는 우지영 교수 LAB실 2")
	_check(Level.WC_OPEN[1][0] - Level.WC_OPEN[0][1] < 0.3, "남녀 화장실 입구가 나란히 붙어 있음")

	# ---- 문이 다 열린 뒤 괴물이 좁은 문을 지나 모든 구역으로 길을 찾는지 (실측 폭 2.5m 복도, 2m 문)
	var nav_map: RID = monster.agent.get_navigation_map()
	var level := get_tree().root.find_child("Main", true, false)
	for goal in level.nav_test_points():
		var path := NavigationServer3D.map_get_path(nav_map, monster.spawn_position, goal, true)
		var reached: bool = path.size() > 0 and Vector2(path[-1].x, path[-1].z).distance_to(Vector2(goal.x, goal.z)) < 0.6
		_check(reached, "괴물 스폰 → (%.0f, %.0f) 길찾기 가능" % [goal.x, goal.z])
		if not reached:
			var closest := NavigationServer3D.map_get_closest_point(nav_map, goal)
			_lines.append("[INFO]   경로 끝 %s, 목표에 가장 가까운 네비 점 %s" % [path[-1] if path.size() > 0 else "없음", closest])

	# ---- 괴물: 빛에 정지 / 빛 끄면 추격  (장애물 없는 서쪽 직선 복도에서)
	player.global_position = Level.FREEZE_TEST_POS
	player.rotation = Vector3(0, -PI / 2, 0)  # +x 방향
	player.head.rotation = Vector3.ZERO
	await _frames(1)
	var forward: Vector3 = -player.global_transform.basis.z
	monster.global_position = player.global_position + forward * 5.0
	player._set_flashlight(true)
	await _frames(3)
	_check(monster.state == monster.State.FROZEN, "손전등 비추면 FROZEN (현재 %s)" % monster.State.keys()[monster.state])
	var frozen_pos: Vector3 = monster.global_position
	await _frames(10)
	var frozen_moved: Vector3 = monster.global_position - frozen_pos
	frozen_moved.y = 0.0  # 바닥에 내려앉는 수직 이동은 무시
	_check(frozen_moved.length() < 0.05, "FROZEN 동안 이동 없음")

	# 네비게이션 진단 정보
	var nm: NavigationMesh = get_tree().root.find_child("NavRegion", true, false).navigation_mesh
	_lines.append("[INFO] 네비메시 폴리곤 수: %d" % (nm.get_polygon_count() if nm else -1))
	var agent: NavigationAgent3D = monster.agent
	agent.target_position = player.global_position
	agent.get_next_path_position()
	_lines.append("[INFO] 경로 점 수: %d, finished=%s, reachable=%s" % [
		agent.get_current_navigation_path().size(), agent.is_navigation_finished(), agent.is_target_reachable()])

	player._set_flashlight(false)
	await _frames(3)
	_check(monster.state == monster.State.CHASE, "손전등 끄면 CHASE (현재 %s)" % monster.State.keys()[monster.state])
	var chase_start: Vector3 = monster.global_position
	await _frames(20)
	_lines.append("[INFO] CHASE 20프레임 이동량: %.2f m (시작 %s → %s)" % [
		monster.global_position.distance_to(chase_start), chase_start, monster.global_position])
	_check(monster.global_position.distance_to(chase_start) > 0.3, "CHASE 중 플레이어 쪽으로 이동")
	_check(Sound.threat() >= 0.55, "추격 중 심장 박동 (위협도 %.2f)" % Sound.threat())

	# ---- 접촉 사망 → 리스폰
	var checkpoint: Vector3 = GameManager.checkpoint_position
	monster.global_position = player.global_position + forward * 0.5
	await _frames(3)
	_check(GameManager.is_dead, "접촉 시 사망")
	await get_tree().create_timer(0.3).timeout
	var to_face: Vector3 = (monster.model.face_position() - player.camera.global_position).normalized()
	_check(rad_to_deg((-player.camera.global_transform.basis.z).angle_to(to_face)) < 12.0 and not hud._center.visible, "사망 연출: 시선이 괴물 얼굴로")
	await get_tree().create_timer(GameManager.SCARE_TIME).timeout
	_check(hud._center.visible, "사망 연출 뒤 안내 글자")
	await get_tree().create_timer(GameManager.RESPAWN_DELAY + 0.5).timeout
	_check(not GameManager.is_dead, "리스폰 완료")
	_check(player.head.rotation == Vector3.ZERO and monster.model.rotation.x == 0.0 and not hud._center.visible, "리스폰 후 시선·괴물 자세 복구")
	_check(player.global_position.distance_to(checkpoint) < 0.5, "체크포인트 위치에서 리스폰")
	_check(monster.global_position.distance_to(monster.spawn_position) < 0.5
		and monster.global_position.distance_to(checkpoint) >= monster.respawn_min_distance - 0.5,
		"괴물은 리스폰 자리에서 먼 순찰점에서 다시 나옴 (%.0f m)" % monster.global_position.distance_to(checkpoint))
	await _check_patrol(checkpoint)
	_check(GameManager.purified_count == GameManager.TOTAL_NODES, "리스폰 후 정제 진행도 유지")

	_check(Sound.noise_layer.volume_db < Sound.NOISE_MAX_DB - 10.0, "정제할수록 데이터 노이즈 소리 감소 (%.1f dB)" % Sound.noise_layer.volume_db)
	_check(monster._static.playing and monster._static.get_playback_position() < monster._static.stream.get_length(),
		"괴물 소리가 끊기지 않고 반복 (루프)")

	# ---- 탈출
	player.global_position = Level.EXIT_POS
	await _frames(3)
	_check(GameManager.has_won, "탈출 트리거 → 승리")

	# ---- 학습: 탈출 후 약도 퀴즈 → 결과 화면의 대피 안내
	await _frames(3)
	var hud2 := get_tree().root.find_child("HUD", true, false)
	var quiz = hud2.quiz
	_check(quiz.visible and quiz.current_answer() != "", "탈출 후 약도 퀴즈 시작")
	_check(not quiz.map.shows_label(quiz.current_answer()) and quiz.map.shown_nodes().is_empty(), "퀴즈 지도는 방 이름·노드가 없는 백지도")
	for k in 3:
		quiz.answer(quiz.current_answer())
		_check(quiz.map.shows_label(quiz.map.highlight.keys()[0]), "퀴즈 %d번: 답한 뒤 정답 이름 공개" % (k + 1))
		await get_tree().create_timer(quiz.FEEDBACK_TIME + 0.2).timeout
	_check(quiz.score == 3 and not quiz.visible, "퀴즈 3문제 정답 처리 (점수 %d)" % quiz.score)
	_check(hud2._center.visible and hud2._center.text.find("비상계단") != -1, "결과 화면에 점수·방 도감·대피 안내")


## 순찰: 문틀에 걸려 멈추지 않고 길목을 벗어나는지, 리스폰 자리가 늘 먼지
func _check_patrol(checkpoint: Vector3) -> void:
	var monster := GameManager.monster
	var player := GameManager.player
	var nav_map: RID = monster.agent.get_navigation_map()
	var points: Array[Vector3] = GameManager.level.patrol_points()
	for p in points:
		var near := NavigationServer3D.map_get_closest_point(nav_map, p)
		_check(Vector2(near.x - p.x, near.z - p.z).length() < 0.3, "순찰점 (%.0f, %.0f) 이 걸을 수 있는 곳" % [p.x, p.z])
	var worst := INF
	for t in get_tree().get_nodes_in_group("terminals"):
		GameManager.checkpoint_position = t.global_position
		for angry in [false, true]:
			monster.enraged = angry
			for k in 8:
				worst = minf(worst, monster._pick_respawn().distance_to(t.global_position))
	GameManager.checkpoint_position = checkpoint
	_check(worst >= monster.respawn_min_distance, "어느 노드에서 다시 시작해도 괴물은 %.0f m 이상 떨어짐" % worst)

	# 예전에 멈추던 자리: ML314 서쪽 문틀에 거의 정면으로 부딪히는 길
	var keep: Vector3 = player.global_position
	player.global_position = Level.START_POS
	monster._change_state(monster.State.IDLE)
	monster._idle_timer = 99.0
	monster.global_position = Vector3(13.643, 0.05, 1.817)
	await _frames(2)
	monster.agent.target_position = Vector3(9.386, 0.1, 1.05)
	await get_tree().create_timer(1.0).timeout
	_check(monster._stuck < 0.5, "문틀에 닿아도 계속 움직임 (막힌 시간 %.1f초)" % monster._stuck)
	await get_tree().create_timer(2.0).timeout
	_check(monster.global_position.x < 12.5, "문틀에 걸려도 미끄러져 빠져나옴 (x %.1f)" % monster.global_position.x)
	player.global_position = keep


func _check_hiding(doors: Array) -> void:
	await get_tree().create_timer(0.8).timeout   # 앞 검사에서 움직이던 문이 멈출 때까지
	var was := {}
	for d in doors:
		was[d] = d.rotation.y
		d.rotation.y = d._closed_rot + deg_to_rad(d.open_angle_deg)
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = GameManager.player.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.35
	var bad: Array[String] = []
	for d in doors:
		var along := Vector3(cos(d._closed_rot), 0, -sin(d._closed_rot))   # 닫힌 문이 뻗는 방향
		var into: Vector3 = d.global_transform.basis.x                      # 열린 문이 뻗는 방향 = 방 안쪽
		var hinge: Vector3 = d.global_position
		var why := ""
		# 문짝 끝을 돌아 문 뒤로 들어가는 길과 숨는 자리에 몸이 들어가는가
		for spot in [hinge + into * (d.width + 0.5) + along * 0.4, hinge + into * (d.width + 0.5) - along * 0.6, hinge + into * 0.7 - along * 0.6]:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.transform = Transform3D(Basis(), spot + Vector3.UP * 0.8)
			q.exclude = [GameManager.player.get_rid(), GameManager.monster.get_rid()]
			if not space.intersect_shape(q, 1).is_empty():
				why += " 자리막힘(%.1f, %.1f)" % [spot.x, spot.z]
		# 복도 → 문간 → 방 안으로 들어오는 괴물의 눈에서 보이지 않는가
		var hide: Vector3 = hinge + into * 0.7 - along * 0.6 + Vector3.UP * 1.4
		for step in [-1.2, -0.4, 0.4, 1.2]:
			var eye: Vector3 = hinge + along * (d.width * 0.5) + into * step + Vector3.UP * 1.6
			var ray := PhysicsRayQueryParameters3D.create(eye, hide)
			ray.exclude = [GameManager.player.get_rid(), GameManager.monster.get_rid()]
			if space.intersect_ray(ray).is_empty():
				why += " 보임(%.1f)" % step
			if Vector2(eye.x - hide.x, eye.z - hide.z).length() < GameManager.monster.kill_distance:
				why += " 닿음(%.1f)" % step
		if why != "":
			bad.append("(%.0f, %.0f)%s" % [hinge.x, hinge.z, why])
	_check(doors.size() == 21 and bad.is_empty(), "문 뒤에 숨을 수 있는 방 문 %d / %d %s" % [doors.size() - bad.size(), doors.size(), bad])
	for d in doors:
		d.rotation.y = was[d]
	await _frames(2)
