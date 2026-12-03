extends Control
## 3층 약도 화면 (학습 기능)
## 레벨 생성기의 map_data() 로 실제 평면(대피안내도 기준)을 그린다.
##   - 방: 들어가 본 방은 파랗게(방 도감), 처음 보는 방은 어둡게
##   - 서버 노드(빨강 = 정제 전, 초록 = 정제 완료), 비상구, 현재 위치(노란 화살표)
##   - 사선 복도 끝의 다른 학과 구역은 회색 빗금
## quiz_mode 에서는 방을 클릭하면 room_clicked(id) 를 보낸다 (엔딩 퀴즈).

signal room_clicked(room_id: String)

var quiz_mode := false:
	set(v):
		quiz_mode = v
		mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
var highlight := {}      # 방 id → 색 (퀴즈 정답·오답 표시)
var show_player := true

var _data := {}
var _scale := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	if GameManager.level and GameManager.level.has_method("map_data"):
		_data = GameManager.level.map_data()
	visible = true
	queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _to_px(p: Vector2) -> Vector2:
	return _offset + p * _scale


func _poly_px(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in poly:
		out.append(_to_px(v))
	return out


func _fit(panel: Rect2) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for poly in _data.get("floors", []):
		for v in poly:
			lo = lo.min(v)
			hi = hi.max(v)
	for v in _data.get("other", PackedVector2Array()):
		lo = lo.min(v)
		hi = hi.max(v)
	var span := hi - lo
	if span.x <= 0.0 or span.y <= 0.0:
		return
	_scale = minf(panel.size.x / span.x, panel.size.y / span.y)
	_offset = panel.position + (panel.size - span * _scale) * 0.5 - lo * _scale


func _draw() -> void:
	if _data.is_empty():
		return
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.93))
	var panel := Rect2(size * Vector2(0.04, 0.14), size * Vector2(0.92, 0.72))
	_fit(panel)

	var title := "SCH 미디어랩스관 3층 — AI·빅데이터학과 구역 (ML301~ML316)"
	draw_string(font, Vector2(0, size.y * 0.06), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(0.85, 0.9, 1.0))
	var sub := "방 도감 %d / %d    ·    [M] 닫기" % [GameManager.visited.size(), GameManager.room_total]
	if quiz_mode:
		sub = "지도에서 방을 클릭하세요"
	draw_string(font, Vector2(0, size.y * 0.06 + 30), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color(0.7, 0.75, 0.8))

	# 다른 학과 구역
	var other: PackedVector2Array = _data.get("other", PackedVector2Array())
	if other.size() >= 3:
		var op := _poly_px(other)
		draw_colored_polygon(op, Color(0.25, 0.25, 0.27, 0.5))
		var oc := (op[0] + op[2]) * 0.5
		draw_string(font, oc + Vector2(-80, 0), "다른 학과 구역", HORIZONTAL_ALIGNMENT_CENTER, 160, 13, Color(0.6, 0.6, 0.62))
		draw_string(font, oc + Vector2(-80, 16), "(ML317~ML328)", HORIZONTAL_ALIGNMENT_CENTER, 160, 12, Color(0.6, 0.6, 0.62))
	# 바닥 (복도·홀·계단)
	for poly in _data.get("floors", []):
		draw_colored_polygon(_poly_px(poly), Color(0.2, 0.22, 0.26))
	# 방
	for r in _data.get("rooms", []):
		var pp := _poly_px(r.poly)
		var col := Color(0.13, 0.14, 0.17)
		if GameManager.visited.has(r.id):
			col = Color(0.16, 0.3, 0.48)
		if highlight.has(r.id):
			col = highlight[r.id]
		draw_colored_polygon(pp, col)
		var closed := pp.duplicate()
		closed.append(pp[0])
		draw_polyline(closed, Color(0.75, 0.8, 0.85), 1.5)
		var c := Vector2.ZERO
		for v in pp:
			c += v
		c /= pp.size()
		var w := 120.0
		var line1: String = r.id
		var line2: String = r.short
		if r.id == "LOBBY":
			line1 = "로비"
			line2 = ""
		elif r.kind == "restroom":
			line1 = "화장실"
			line2 = "남" if r.id.begins_with("남") else "여"
		elif line2.find("공석") != -1:
			line2 = "공석"
		draw_string(font, c + Vector2(-w * 0.5, -2), line1, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(0.95, 0.95, 0.95))
		if line2 != "":
			draw_string(font, c + Vector2(-w * 0.5, 13), line2, HORIZONTAL_ALIGNMENT_CENTER, w, 11, Color(0.75, 0.8, 0.85))
	# 서버 노드
	for t in get_tree().get_nodes_in_group("terminals"):
		var tp := _to_px(Vector2(t.global_position.x, t.global_position.z))
		var tc := Color(0.3, 1.0, 0.5) if t.purified else Color(1.0, 0.25, 0.3)
		draw_rect(Rect2(tp - Vector2(6, 6), Vector2(12, 12)), tc)
		draw_string(font, tp + Vector2(-40, -10), "노드 %d" % t.node_index, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, tc)
	# 비상구
	var ex := _to_px(_data.get("exit", Vector2.ZERO))
	draw_rect(Rect2(ex - Vector2(7, 7), Vector2(14, 14)), Color(0.1, 0.9, 0.35))
	draw_string(font, ex + Vector2(-50, 24), "비상구", HORIZONTAL_ALIGNMENT_CENTER, 100, 13, Color(0.3, 1.0, 0.5))
	# 현재 위치
	var p := GameManager.player
	if show_player and p and not quiz_mode:
		var pp2 := _to_px(Vector2(p.global_position.x, p.global_position.z))
		var fwd3: Vector3 = -p.global_transform.basis.z
		var fwd := Vector2(fwd3.x, fwd3.z).normalized()
		var side := Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([pp2 + fwd * 12, pp2 - fwd * 7 + side * 7, pp2 - fwd * 7 - side * 7]), Color(1.0, 0.85, 0.2))
	# 쪽지 뒷면 메모: 괴물의 특징 (플레이테스트 #16 요청)
	if not quiz_mode:
		draw_string(font, Vector2(0, size.y * 0.885), "메모 — 글리치 교수: 빛을 비추면 굳는다 · 끄면 달려온다 · 소리를 듣고 온다 · 닫힌 문 너머는 못 본다",
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1.0, 0.75, 0.55))
	# 범례
	var legend := "■ 들어가 본 방   ■ 아직 안 가 본 방   ■ 서버 노드(빨강 정제 전 / 초록 완료)   ■ 비상구   ▲ 현재 위치"
	draw_string(font, Vector2(0, size.y * 0.93), legend, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(0.7, 0.75, 0.8))


## 화면 좌표의 방 id (없으면 "")
func room_at(px: Vector2) -> String:
	for r in _data.get("rooms", []):
		if Geometry2D.is_point_in_polygon(px, _poly_px(r.poly)):
			return r.id
	return ""


func _gui_input(event: InputEvent) -> void:
	if quiz_mode and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := room_at(event.position)
		if id != "":
			room_clicked.emit(id)
			accept_event()
