extends Control
## 엔딩 약도 퀴즈 (학습 기능)
## 탈출하면 방 이름이 지워진 백지도 위에서 "○○은 어디였을까요?" 3문제를 클릭으로 맞힌다.
## 끝나면 finished(score, total) 를 보낸다.

signal finished(score: int, total: int)

const QUESTION_COUNT := 3
const FEEDBACK_TIME := 2.0   # 정답 방 이름을 읽을 시간

var map: Control
var score := 0
var _questions: Array = []
var _index := 0
var _busy := false
var _label: Label
var _feedback: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	map = preload("res://scripts/floor_map.gd").new()
	add_child(map)
	map.room_clicked.connect(answer)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_label.offset_top = 100
	_label.offset_bottom = 140
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.add_theme_font_size_override("font_size", 22)
	add_child(_feedback)
	_feedback.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_feedback.offset_top = -110
	_feedback.offset_bottom = -70


## 문제 풀: 약도에 실제로 있는 방만 쓴다. 교수 연구실 하나는 성함으로 묻는다.
func _build_pool() -> Array:
	var ids := {}
	var profs: Array = []
	for r in map._data.get("rooms", []):
		ids[r.id] = r
		if r.kind == "prof" and r.short.find("공석") == -1 and r.short != "":
			profs.append(r)
	var pool: Array = []
	var fixed := [
		["ML303", "서버 노드가 있던 서버실(ML303)은 어디였을까요?"],
		["ML304", "프로그래밍 실습을 하는 PC실(ML304)은 어디일까요?"],
		["ML315", "학회실(ML315)은 어디였을까요?"],
		["ML306", "학과 회의실(ML306)은 어디일까요?"],
		["LOBBY", "VR 체험 코너가 있는 학과 로비는 어디일까요?"],
		["ML316", "우리 학과 구역의 마지막 방, ML316 LAB실은 어디일까요?"],
		["ML314", "칠판 앞에 서버 노드가 있던 강의실 ML314는 어디였을까요?"],
	]
	for q in fixed:
		if ids.has(q[0]):
			pool.append({"answer": q[0], "text": q[1]})
	if not profs.is_empty():
		var p: Dictionary = profs.pick_random()
		pool.append({"answer": p.id, "text": "%s 교수님 연구실은 어디일까요?" % p.short})
	return pool


func start() -> void:
	visible = true
	score = 0
	_index = 0
	_busy = false
	map.highlight = {}
	map.show_player = false
	map.open()
	map.quiz_mode = true
	var pool := _build_pool()
	pool.shuffle()
	_questions = pool.slice(0, mini(QUESTION_COUNT, pool.size()))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_question()


func current_answer() -> String:
	return _questions[_index].answer if _index < _questions.size() else ""


func _show_question() -> void:
	_feedback.text = ""
	map.highlight = {}
	_label.text = "약도 퀴즈 %d / %d   ·   %s" % [_index + 1, _questions.size(), _questions[_index].text]


## 방을 골랐을 때 (약도 클릭, 또는 테스트에서 직접 호출)
func answer(room_id: String) -> void:
	if _busy or _index >= _questions.size():
		return
	_busy = true
	var correct: String = _questions[_index].answer
	map.highlight = {correct: Color(0.15, 0.6, 0.3)}
	if room_id == correct:
		score += 1
		Sound.play("quiz_ok", -8.0, 1.0)
		_feedback.text = "정답!"
		_feedback.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	else:
		map.highlight[room_id] = Color(0.65, 0.15, 0.15)
		Sound.play("quiz_no", -14.0, 1.0)
		_feedback.text = "아쉬워요 — 초록색이 정답입니다"
		_feedback.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
	await get_tree().create_timer(FEEDBACK_TIME).timeout
	_index += 1
	_busy = false
	if _index < _questions.size():
		_show_question()
	else:
		map.quiz_mode = false
		visible = false
		finished.emit(score, _questions.size())
