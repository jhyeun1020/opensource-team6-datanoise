extends Control
## HUD (담당 C 또는 D)
## 배터리, 정제 진행도, 상호작용 프롬프트, 사망/탈출 화면, 괴물 상태 디버그 표시.
## 학습 기능: 방 안내 팝업, 방 도감 개수, [M] 3층 약도, 탈출 후 약도 퀴즈와 대피 안내.

var _nodes: Label
var _battery: ProgressBar
var _flash_label: Label
var _prompt: Label
var _center_bg: ColorRect
var _center: Label
var _debug: Label
var _dex: Label          # 방 도감
var _toast: Label        # 방 안내
var _toast_t := 0.0
var map: Control         # [M] 3층 약도
var quiz: Control        # 탈출 후 약도 퀴즈


func _ready() -> void:
	_build()
	GameManager.node_purified.connect(_on_node_purified)
	GameManager.player_died.connect(_on_player_died)
	GameManager.player_respawned.connect(func(_pos): _hide_center())
	GameManager.game_won.connect(_on_game_won)
	GameManager.room_entered.connect(_on_room_entered)
	GameManager.map_picked.connect(_on_map_picked)
	quiz.finished.connect(_on_quiz_finished)
	_show_toast("북쪽 계단실\n로비 문 옆 받침대의 쪽지를 주워 보자  [E]", 5.0)
	# 플레이어/괴물은 같은 프레임에 _ready 되므로 한 프레임 뒤에 연결한다.
	await get_tree().process_frame
	_dex.text = "방 도감  %d / %d" % [GameManager.visited.size(), GameManager.room_total]
	var p := GameManager.player
	if p:
		_flash_label.text = "손전등 [F]  %s" % ("ON" if p.flashlight_on else "OFF")
		p.battery_changed.connect(func(ratio: float): _battery.value = ratio)
		p.flashlight_toggled.connect(func(on: bool): _flash_label.text = "손전등 [F]  %s" % ("ON" if on else "OFF"))
		p.interact_target_changed.connect(_on_interact_target_changed)
	var m := GameManager.monster
	if m:
		m.state_changed.connect(func(state_name: String): _debug.text = "MONSTER: " + state_name)


func _on_interact_target_changed(target: Node) -> void:
	_prompt.visible = target != null
	if target:
		var custom = target.get("prompt_text")  # 대상이 문구를 정하면 그걸 쓴다 (예: 로비 문)
		_prompt.text = custom if custom is String else "[E]  터미널 정제"


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.has_won and event.is_action_pressed("restart"):
		GameManager.restart()
	elif event.is_action_pressed("map"):
		toggle_map()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F3:
		_debug.visible = not _debug.visible


## [M] 약도 열고 닫기 (쪽지를 주운 뒤, 정제·사망·탈출 중이 아닐 때)
func toggle_map() -> void:
	if map.visible:
		map.visible = false
		Sound.play("paper", -6.0)
		return
	if GameManager.has_map and not GameManager.in_minigame and not GameManager.is_dead and not GameManager.has_won:
		map.open()
		Sound.play("paper_unfold", -2.0)


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
		if _toast_t <= 0.0:
			_toast.visible = false
	if map.visible and (GameManager.in_minigame or GameManager.is_dead):
		map.visible = false


func _show_toast(text: String, seconds := 3.5) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_t = seconds


func _on_room_entered(_id: String, title: String, desc: String, first_time: bool) -> void:
	_dex.text = "방 도감  %d / %d" % [GameManager.visited.size(), GameManager.room_total]
	_show_toast(title + "\n" + desc + ("\n방 도감 +1" if first_time else ""))


func _on_map_picked() -> void:
	_dex.visible = true
	_show_toast("3층 약도를 얻었다  ·  [M] 키로 펼치기\n뒷면 메모: 놈은 빛을 비추면 굳는다. 끄는 순간 달려온다.\n소리를 듣고 오지만, 닫힌 문 너머는 보지 못한다.
약도 아래에 서버 노드를 찾는 단서 3개가 적혀 있다.", 8.0)


# ---------------------------------------------------------------- 구성

func _build() -> void:
	_nodes = Label.new()
	_nodes.text = "정제된 노드  0 / %d" % GameManager.TOTAL_NODES
	_nodes.add_theme_font_size_override("font_size", 20)
	add_child(_nodes)
	_nodes.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_nodes.offset_left = 24
	_nodes.offset_top = 20
	_nodes.offset_right = 420
	_nodes.offset_bottom = 50

	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.offset_left = 24
	box.offset_top = -90
	box.offset_right = 304
	box.offset_bottom = -24
	_flash_label = Label.new()
	_flash_label.text = "손전등 [F]  OFF"
	_flash_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_flash_label)
	_battery = ProgressBar.new()
	_battery.min_value = 0.0
	_battery.max_value = 1.0
	_battery.value = 1.0
	_battery.show_percentage = false
	_battery.custom_minimum_size = Vector2(280, 16)
	box.add_child(_battery)

	var cross := Label.new()
	cross.text = "·"
	cross.add_theme_font_size_override("font_size", 28)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(cross)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -16
	cross.offset_right = 16
	cross.offset_top = -16
	cross.offset_bottom = 16

	_prompt = Label.new()
	_prompt.text = "[E]  터미널 정제"
	_prompt.visible = false
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 22)
	add_child(_prompt)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -250
	_prompt.offset_right = 250
	_prompt.offset_top = -170
	_prompt.offset_bottom = -120

	_center_bg = ColorRect.new()
	_center_bg.color = Color(0, 0, 0, 0.88)
	_center_bg.visible = false
	_center_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_bg)
	_center_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_center = Label.new()
	_center.visible = false
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.add_theme_font_size_override("font_size", 34)
	add_child(_center)
	_center.set_anchors_preset(Control.PRESET_CENTER)
	_center.offset_left = -450
	_center.offset_right = 450
	_center.offset_top = -200
	_center.offset_bottom = 200

	_dex = Label.new()
	_dex.text = "방 도감  0 / %d" % GameManager.room_total
	_dex.add_theme_font_size_override("font_size", 16)
	_dex.modulate = Color(0.75, 0.85, 1.0)
	add_child(_dex)
	_dex.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dex.offset_left = 24
	_dex.offset_top = 50
	_dex.offset_right = 420
	_dex.offset_bottom = 74

	_toast = Label.new()
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_toast.add_theme_constant_override("outline_size", 6)
	add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_top = 90
	_toast.offset_bottom = 190

	map = preload("res://scripts/floor_map.gd").new()
	add_child(map)
	quiz = preload("res://scripts/quiz.gd").new()
	add_child(quiz)

	_debug = Label.new()
	_debug.text = "MONSTER: DORMANT"
	_debug.visible = false   # 개발용. 에디터 실행에서만 F3 으로 켠다
	_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_debug.add_theme_font_size_override("font_size", 14)
	_debug.modulate = Color(1, 1, 1, 0.5)
	add_child(_debug)
	_debug.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_debug.offset_left = -380
	_debug.offset_right = -24
	_debug.offset_top = 20
	_debug.offset_bottom = 44


# ---------------------------------------------------------------- 이벤트

func _on_node_purified(_index: int, count: int) -> void:
	_nodes.text = "정제된 노드  %d / %d" % [count, GameManager.TOTAL_NODES]
	if count >= GameManager.TOTAL_NODES:
		_show_toast("비상구가 열렸다 — 남쪽 비상계단으로 대피하라\n괴물이 더 빨라지고 귀가 밝아졌다", 6.0)


func _on_player_died() -> void:
	await get_tree().create_timer(GameManager.SCARE_TIME).timeout  # 먼저 괴물 얼굴이 보인다
	if not GameManager.is_dead:
		return
	_show_center("SIGNAL LOST\n\n괴물과 접촉했다.\n마지막 정제 지점으로 복귀합니다.", Color(1.0, 0.25, 0.3))


func _on_game_won() -> void:
	map.visible = false
	_toast.visible = false
	quiz.start()


func _on_quiz_finished(score: int, total: int) -> void:
	_show_center("ESCAPED\n\n약도 퀴즈 %d / %d   ·   방 도감 %d / %d\n\n대피 안내: 불이 나면 엘리베이터 대신 비상계단으로.\n대피안내도의 초록 비상구 표시를 따라가세요.\n\n[R]  다시 시작"
		% [score, total, GameManager.visited.size(), GameManager.room_total], Color(0.4, 1.0, 0.6))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_center(text: String, color: Color) -> void:
	_center.text = text
	_center.add_theme_color_override("font_color", color)
	_center.visible = true
	_center_bg.visible = true


func _hide_center() -> void:
	_center.visible = false
	_center_bg.visible = false
