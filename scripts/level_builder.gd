@tool
extends Node3D
## 레벨 생성기 (담당 D) — SCH 미디어랩스관 3층 (AI·빅데이터학과 구역)
##
## 평면은 3층 '비상시 대피안내도'(reference/ 사진)를 그대로 옮겼고, 방 종류는 현장 영상으로 확인했다.
## 축척은 대피안내도 1px = 0.0268m. Polycam 스캔 실측(복도 폭 2.4m, 실습실 14.6 x 7.5m)과 맞는다.
## 아래 좌표는 모두 '실제 미터'이고, 만들 때 MAP_SCALE 배 키운다(플레이 공간 확보, 비율은 그대로).
##
## 실제 좌표계: X = 동쪽(+), Z = 남쪽(+). 원점 = 화장실 서쪽 벽과 본 복도 중심선이 만나는 곳.
##   본 복도  X 0 ~ 51.1 (동쪽 끝 창문), 벽 중심 Z ±1.18
##   북쪽 줄  화장실, ML301, ML302, 로비(엘리베이터), ML303 서버실 + 북쪽 계단(시작), ML304 PC실, ML305, ML306
##   남쪽 줄  남쪽 계단·엘리베이터(탈출), ML314, ML313 강의실, ML312~ML307 교수연구실
##   서쪽     기둥이 있는 홀, ML315 학회실, ML316 LAB실, 북서쪽으로 뻗는 사선 복도(ML316 지나면 다른 학과 구역 → 막힘)
##
## 게임 흐름 (기획안 6p를 실제 층에 맞춤, 정제 순서는 자유):
##   북쪽 계단실에서 시작 → E로 로비 문을 열고 3층으로 들어간다
##   서버 노드 3개: ML303 서버실 / ML314 강의실 / ML315 학회실. 첫 정제 후 괴물이 깨어난다.
##   3개를 모두 정제하면 홀 옆 남쪽 비상계단 문(비상구, 메인 게이트)이 열린다 → 대피 동선대로 탈출
##   (엘리베이터는 '화재 시 사용 금지' — 대피안내도 규칙을 그대로 따른다)
##
## @tool 이라 에디터에서 main.tscn 을 열면 맵이 그대로 보인다.
## 문은 Doors 아래에 두어 네비메시에서 제외한다.

const TOTAL_NODES := 3  # GameManager.TOTAL_NODES 와 같은 값 (에디터에서는 자동로드를 못 쓰므로 복사)

const TerminalScene := preload("res://scenes/terminal.tscn")
const DoorScene := preload("res://scenes/door.tscn")
const StartDoorScript := preload("res://scripts/start_door.gd")
const RoomDoorScript := preload("res://scripts/room_door.gd")
const MapNoteScript := preload("res://scripts/map_note.gd")

const MAP_SCALE := 1.6     # 실제 평면을 몇 배로 키울지 (1.0 = 실제 크기, 복도 2.4m)
const WALL_H := 3.0
const WALL_T := 0.3
const DOOR_H := 2.2        # 출입구 높이. 그 위는 인방(벽 조각)으로 막는다
const HIDE_GAP := 1.15     # 문을 열었을 때 문짝과 옆벽 사이에 남기는 공간 (키운 뒤 m). 문 뒤에 숨는 자리
const DOOR_REAL := 1.0     # 방 출입구 폭 (실제 m). 키운 뒤 1.6m → 괴물(반지름 0.5)이 지나감

# ---------------------------------------------------------------- 실제 평면 (m)
const CW := 1.18           # 본 복도 벽 중심 (Z = ±CW)
const NORTH_OUT := -8.68   # 북쪽 바깥 벽
const SOUTH_OUT := 8.68    # 남쪽 바깥 벽
const EAST_END := 51.1     # 동쪽 끝 벽

# 복도에 붙은 네모난 방: [이름, 종류, x0, x1, 복도 반대쪽 벽 z, 문 중심 x 목록, (표지 문구, 생략 가능)]
# 교수연구실 문패는 실제 문패처럼 교수님 성함을 적는다 (ML311 은 공석). LAB실은 담당 교수님 성함을 적는다.
# 종류: restroom / lab / server / pc / meeting / lecture / prof
const NORTH_ROOMS := [
	["남자화장실", "restroom", 0.0, 3.8, NORTH_OUT, []],   # 입구는 _build_restrooms
	["여자화장실", "restroom", 3.8, 7.6, NORTH_OUT, []],
	["ML301", "lab", 7.6, 11.0, NORTH_OUT, [8.3], "김재윤 교수 LAB실"],
	["ML302", "lab", 11.0, 14.5, NORTH_OUT, [13.9], "김진형 교수 LAB실"],
	["ML303", "server", 21.8, 29.0, -5.5, [22.5]],
	["ML304", "pc", 29.0, 43.6, NORTH_OUT, [29.7, 43.0]],
	["ML305", "lab", 43.6, 47.4, NORTH_OUT, [44.4], "우지영 교수 LAB실 2"],
	["ML306", "meeting", 47.4, 51.1, NORTH_OUT, [50.5]],
]
const SOUTH_ROOMS := [
	["ML314", "lecture", 7.4, 18.1, SOUTH_OUT, [8.25, 17.6]],
	["ML313", "lecture", 18.1, 29.0, SOUTH_OUT, [18.8, 28.4]],
	["ML312", "prof", 29.0, 32.6, SOUTH_OUT, [29.7], "김진형 교수 연구실"],
	["ML311", "prof", 32.6, 36.4, SOUTH_OUT, [35.8], "교수 연구실 (공석)"],
	["ML310", "prof", 36.4, 40.0, SOUTH_OUT, [37.0], "우지영 교수 연구실"],
	["ML309", "prof", 40.0, 43.6, SOUTH_OUT, [43.0], "김재윤 교수 연구실"],
	["ML308", "prof", 43.6, 47.4, SOUTH_OUT, [44.3], "조정기 교수 연구실"],
	["ML307", "lab", 47.4, 51.1, SOUTH_OUT, [50.4], "조정기 교수 LAB실"],
]
# 방 안내(학습용 한 줄 설명). 방에 처음 들어가면 화면에 뜨고 방 도감에 쌓인다.
const KIND_DESC := {
	"restroom": "화장실",
	"lab": "AI·빅데이터학과 LAB실 — 연구실·프로젝트 공간",
	"server": "학과 서버실 — 실습용 서버 장비가 있는 곳 (복도 쪽 유리벽)",
	"pc": "PC실 — 컴퓨터 실습 수업이 열리는 강의실",
	"meeting": "학과 회의실",
	"lecture": "강의실 — 전공 수업이 열리는 곳",
	"prof": "교수 연구실 — 면담은 미리 메일로 약속하고 찾아가요",
}
const KIND_LABEL := {
	"restroom": "", "lab": "AI·빅데이터 LAB실", "server": "서버실", "pc": "PC실",
	"meeting": "회의실", "lecture": "강의실", "prof": "교수연구실",
}

# 로비 (북쪽, 복도 쪽으로 트여 있음), 북쪽 계단실(시작), 로비 엘리베이터(장식)
const LOBBY_X := Vector2(14.5, 21.8)
const STAIR_N := {"x0": 21.8, "x1": 29.0, "z0": -5.5, "z1": NORTH_OUT}
const START_DOOR_Z := Vector2(-6.5, -5.5)   # 계단실 → 로비 문 (계단실 서쪽 벽)
const LOBBY_EV := {"x0": 14.5, "x1": 17.5, "z0": -5.6}

# 남쪽 계단(잠김)과 탈출 엘리베이터
const STAIR_S_X := Vector2(4.5, 7.4)
const EV_S := {"x0": 2.1, "x1": 4.5, "z_eps": 3.6, "z_car": 5.9, "door": Vector2(6.5, 8.1)}
# EPS·TPS 창고 (청소도구 보관, 들어갈 수 있음): 엘리베이터 북쪽에 나란히, 문은 북쪽(복도 쪽) 면
const EPS_SPLIT := 3.3
const EPS_DOOR := [2.3, 3.1]
const TPS_DOOR := [3.5, 4.3]
const STAIR_S_DOOR := [5.0, 6.0]          # 남쪽 비상계단 입구 (복도 남쪽 벽) = 탈출 비상구

# 화장실 (대피안내도): 복도에서 나란히 붙은 두 입구로 직진 → 남자는 왼쪽, 여자는 오른쪽 문.
# 가운데 장애인화장실 두 칸. 깊이 b 는 복도 쪽 벽에서 안쪽으로 잰 거리.
const WC_MID := 3.8
const WC_OPEN := [[2.45, 3.7], [3.9, 5.15]]  # 복도 쪽 입구 (문 없음), 사이 칸막이
const WC_BOX_HALF := 2.05                    # WC_MID 에서 안쪽 문이 달린 벽까지
const WC_DOOR_B := [0.81, 1.81]              # 안쪽 문 (문 뒤 HIDE_GAP 확보)
const WC_BOX_B := [1.95, 3.35]               # 장애인화장실 앞뒤 벽
const WC_STALL_B := 4.4

# 서쪽 홀·사선 날개 (대피안내도에서 잰 꼭짓점)
const HALL_NW := Vector2(-2.28, -CW)        # 사선 복도 북동쪽 벽이 시작하는 곳
const ML315 := [Vector2(-3.75, 1.23), Vector2(-1.21, 3.64), Vector2(-1.21, SOUTH_OUT), Vector2(-6.83, SOUTH_OUT), Vector2(-9.25, 6.06)]  # A B C D E
const ML316_G := Vector2(-6.83, -1.58)      # ML316 과 ML317 경계가 사선 복도 벽과 만나는 점
const DIAG_PAST_G := 1.5                    # ML316 을 지나 막힘까지 거리
const ML316_LABEL := "우지영 교수 LAB실"
const ML316_DOOR_FROM_G := 1.51             # 문 뒤 HIDE_GAP 을 남긴 문 중심 (옆벽에서)
const ML315_DOOR_FROM_A := 1.51
const ML328_DOOR_T := 3.3                   # 사선 복도 북동쪽 벽의 ML328(다른 학과) 문 위치
const PILLAR := Vector2(0.24, 1.53)

# 남쪽 비상계단 문(메인 게이트)만 정제 3개를 요구한다. 방화셔터는 없앴다(정제 순서 자유, 탐색 중심).

# 스모크 테스트가 쓰는 좌표 (월드 좌표 = 실제 x MAP_SCALE)
const START_POS := Vector3(23.0 * MAP_SCALE, 0.1, -6.0 * MAP_SCALE)   # 로비 문 정면
const START_YAW := PI / 2                       # 서쪽(-x, 로비 문)을 본다
const EXIT_POS := Vector3(5.9 * MAP_SCALE, 0.1, 4.2 * MAP_SCALE)    # 남쪽 비상계단 안
const MONSTER_SPAWN := Vector3(9.0 * MAP_SCALE, 0.1, 0.0)
# 괴물 순찰점 (복도·로비): 서쪽 홀, ML314 앞, 로비, PC실 앞, 동쪽 끝
const PATROL: Array[Vector3] = [
	Vector3(-1.0, 0.0, 0.0), Vector3(9.0, 0.0, 0.0), Vector3(18.0, 0.0, -2.0),
	Vector3(32.0, 0.0, 0.0), Vector3(47.0, 0.0, 0.0),
]
const FREEZE_TEST_POS := Vector3(35.0 * MAP_SCALE, 0.1, 0.0)  # 동쪽 복도, 장애물 없음, +x를 보고 선다

@onready var nav_region: NavigationRegion3D = $NavRegion
@onready var doors_root: Node3D = $Doors

var _extras: Node3D
var _floor_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _rack_mat: StandardMaterial3D
var _desk_mat: StandardMaterial3D
var _metal_mat: StandardMaterial3D
var _debris_mat: StandardMaterial3D
var _board_mat: StandardMaterial3D
var _screen_mat: StandardMaterial3D
var _shelf_mat: StandardMaterial3D
var _book_mat: StandardMaterial3D
var _locker_mat: StandardMaterial3D
var _counter_mat: StandardMaterial3D
var _white_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _window_mat: StandardMaterial3D
var _seat_mat: StandardMaterial3D
var _ev_mat: StandardMaterial3D
var _cabinet_mat: StandardMaterial3D
var _plant_mat: StandardMaterial3D
var _red_mat: StandardMaterial3D
var _exit_sign_mat: StandardMaterial3D

var _nav_points: Array[Vector3] = []   # 방마다 문 안쪽 한 점 (스모크 테스트 길찾기 검사용)
var _map_rooms: Array = []             # 약도·방 도감: {id, title, short, desc, kind, poly(월드 x-z)}
var _map_floors: Array = []            # 약도 바탕: 복도·홀·계단 등 바닥 다각형


func _ready() -> void:
	rebuild()
	if Engine.is_editor_hint():
		return
	GameManager.level = self
	GameManager.room_total = _map_rooms.size()
	_place_ambient_sounds()
	var finale := preload("res://scripts/finale.gd").new()
	finale.name = "Finale"
	add_child(finale)
	finale.setup(_extras)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh()


## 괴물이 오가는 순찰점 (월드 좌표)
func patrol_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in PATROL:
		out.append(p * MAP_SCALE + Vector3.UP * 0.1)
	return out


func rebuild() -> void:
	for child in nav_region.get_children():
		child.free()
	for child in doors_root.get_children():
		child.free()
	var old := get_node_or_null("Generated")
	if old:
		old.free()
	_extras = Node3D.new()
	_extras.name = "Generated"
	add_child(_extras)
	_nav_points.clear()
	_map_rooms.clear()
	_map_floors.clear()

	_make_materials()
	_build_floors()
	_build_walls()
	_build_rooms()
	_build_lobby_and_stairs()
	_build_hall_and_wing()
	_place_gate_and_exit()
	_place_terminals()
	_place_lights()
	_place_safety()
	_place_map_note()


## 위치 환경음 (게임 실행 중에만. 에디터에서는 소리를 내지 않는다)
## ML303 서버실: 서버 랙 팬 소리. 복도에서도 유리벽 너머로 웅웅거린다.
func _place_ambient_sounds() -> void:
	var spot := Node3D.new()
	spot.name = "ServerRoomHum"
	_extras.add_child(spot)
	var c := _w(25.4, -3.4)
	spot.position = Vector3(c.x, 0.0, c.y)
	Sound.attach_loop(spot, "server_hum", -4.0, 3.0, 22.0, 1.5)


## 스모크 테스트용: 괴물이 길을 찾아 들어갈 수 있어야 하는 점들
func nav_test_points() -> Array[Vector3]:
	return _nav_points


# ---------------------------------------------------------------- 좌표

func _w(x: float, z: float) -> Vector2:
	return Vector2(x, z) * MAP_SCALE


func _wv(p: Vector2) -> Vector2:
	return p * MAP_SCALE


func _diag_d() -> Vector2:
	# 사선 복도 방향 (홀 → 북서쪽). ML316 의 복도 쪽 벽 A→G 방향
	return (ML316_G - ML315[0]).normalized()


func _diag_n() -> Vector2:
	# 사선 복도 남서쪽 벽에서 북동쪽 벽을 향하는 방향
	var d := _diag_d()
	return Vector2(-d.y, d.x) if Vector2(-d.y, d.x).dot(HALL_NW - ML315[0]) > 0.0 else Vector2(d.y, -d.x)


func _diag_width() -> float:
	return (HALL_NW - ML315[0]).dot(_diag_n())


func _diag_s1() -> Vector2:   # 막힘 지점의 남서쪽 끝 (실제 m)
	return ML316_G + _diag_d() * DIAG_PAST_G


func _diag_s2() -> Vector2:   # 막힘 지점의 북동쪽 끝
	return _diag_s1() + _diag_n() * _diag_width()


# ---------------------------------------------------------------- 재질

func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _make_materials() -> void:
	_floor_mat = _mat(Color(0.16, 0.17, 0.2), 0.9)
	_floor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wall_mat = _mat(Color(0.22, 0.23, 0.27))
	_rack_mat = _mat(Color(0.08, 0.09, 0.11), 0.35, 0.7)
	_desk_mat = _mat(Color(0.28, 0.29, 0.31), 0.7)
	_metal_mat = _mat(Color(0.35, 0.36, 0.38), 0.3, 0.8)
	_debris_mat = _mat(Color(0.18, 0.16, 0.14), 1.0)
	_board_mat = _mat(Color(0.06, 0.16, 0.1), 0.9)
	_screen_mat = _mat(Color(0.02, 0.02, 0.03), 0.3)
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(0.1, 0.18, 0.3)
	_screen_mat.emission_energy_multiplier = 0.4
	_shelf_mat = _mat(Color(0.2, 0.14, 0.09), 0.8)
	_book_mat = _mat(Color(0.3, 0.12, 0.1), 0.9)
	_locker_mat = _mat(Color(0.3, 0.24, 0.16), 0.7)
	_counter_mat = _mat(Color(0.45, 0.25, 0.05), 0.6)
	_white_mat = _mat(Color(0.7, 0.7, 0.68), 0.4)
	_glass_mat = _mat(Color(0.55, 0.7, 0.75, 0.22), 0.05, 0.4)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_window_mat = _mat(Color(0.03, 0.05, 0.09), 0.1, 0.5)
	_window_mat.emission_enabled = true
	_window_mat.emission = Color(0.05, 0.08, 0.15)
	_window_mat.emission_energy_multiplier = 0.3
	_seat_mat = _mat(Color(0.06, 0.06, 0.07), 0.6)
	_ev_mat = _mat(Color(0.25, 0.21, 0.19), 0.6)     # 엘리베이터 주변 짙은 갈색 패널 (영상)
	_cabinet_mat = _mat(Color(0.55, 0.47, 0.36), 0.7)  # 베이지 수납장
	_plant_mat = _mat(Color(0.12, 0.35, 0.15), 0.9)
	_red_mat = _mat(Color(0.7, 0.05, 0.05), 0.5)
	_exit_sign_mat = _mat(Color(0.05, 0.4, 0.15), 0.5)
	_exit_sign_mat.emission_enabled = true
	_exit_sign_mat.emission = Color(0.1, 0.9, 0.3)
	_exit_sign_mat.emission_energy_multiplier = 1.5


# ---------------------------------------------------------------- 바닥

func _build_floors() -> void:
	# 본 복도
	_floor_rect_r(0.0, EAST_END, -CW, CW)
	# 로비, 북쪽 계단실
	_floor_rect_r(LOBBY_X.x, LOBBY_X.y, NORTH_OUT, -CW)
	_floor_rect_r(STAIR_N.x0, STAIR_N.x1, STAIR_N.z1, STAIR_N.z0)
	# 홀 + 사선 복도 (막힘까지)
	var a: Vector2 = ML315[0]
	var b: Vector2 = ML315[1]
	var c: Vector2 = ML315[2]
	var hall := PackedVector2Array([
		Vector2(0.0, -CW), HALL_NW, _diag_s2(), _diag_s1(), a, b, c,
		Vector2(EV_S.x0, SOUTH_OUT), Vector2(EV_S.x0, EV_S.z_eps), Vector2(EV_S.x1, EV_S.z_eps),
		Vector2(EV_S.x1, CW), Vector2(0.0, CW)])
	_floor_poly_r(hall)
	# 남쪽 비상계단 (탈출)
	_floor_rect_r(STAIR_S_X.x, STAIR_S_X.y, CW, SOUTH_OUT)


# ---------------------------------------------------------------- 벽

func _build_walls() -> void:
	var gap := DOOR_REAL * 0.5
	# 본 복도 북쪽 벽 (홀 북쪽 경계부터 로비 서쪽까지, 로비 동쪽부터 동쪽 끝까지)
	var n_gaps: Array = []
	var n_gaps2: Array = []
	for r in NORTH_ROOMS:
		for dx in r[5]:
			var g := [_door_x(r, dx) - gap, _door_x(r, dx) + gap]
			if dx < LOBBY_X.x:
				n_gaps.append(g)
			else:
				n_gaps2.append(g)
	n_gaps.append_array(WC_OPEN)
	_wall_r(Vector2(HALL_NW.x, -CW), Vector2(LOBBY_X.x, -CW), n_gaps)
	# ML303 서버실 앞은 유리벽 (영상 #29~#37), 나머지는 일반 벽
	var g303: Array = []
	var g_rest: Array = []
	for g in n_gaps2:
		if g[0] < STAIR_N.x1:
			g303.append(g)
		else:
			g_rest.append(g)
	_glass_wall_r(Vector2(LOBBY_X.y, -CW), Vector2(STAIR_N.x1, -CW), g303)
	_wall_r(Vector2(STAIR_N.x1, -CW), Vector2(EAST_END, -CW), g_rest)
	# 본 복도 남쪽 벽 (남쪽 계단 앞부터 동쪽 끝까지)
	var s_gaps: Array = []
	for r in SOUTH_ROOMS:
		for dx in r[5]:
			s_gaps.append([_door_x(r, dx) - gap, _door_x(r, dx) + gap])
	s_gaps.append(STAIR_S_DOOR)
	_wall_r(Vector2(STAIR_S_X.x, CW), Vector2(EAST_END, CW), s_gaps)
	# 동쪽 끝 벽, 바깥 벽
	_wall_r(Vector2(EAST_END, NORTH_OUT), Vector2(EAST_END, SOUTH_OUT))
	_wall_r(Vector2(0.0, NORTH_OUT), Vector2(EAST_END, NORTH_OUT))
	_wall_r(Vector2(ML315[3].x, SOUTH_OUT), Vector2(EAST_END, SOUTH_OUT))
	# 북쪽 칸막이
	for x in [0.0, 3.8, 7.6, 11.0, LOBBY_X.x, 29.0, 43.6, 47.4]:
		_wall_r(Vector2(x, -CW), Vector2(x, NORTH_OUT))
	# 로비 동쪽 벽 = ML303·계단실 서쪽 벽 (계단실 부분에 로비 문)
	_wall_r(Vector2(LOBBY_X.y, -CW), Vector2(LOBBY_X.y, NORTH_OUT), [[START_DOOR_Z.x, START_DOOR_Z.y]])
	_wall_r(Vector2(STAIR_N.x0, STAIR_N.z0), Vector2(STAIR_N.x1, STAIR_N.z0))   # ML303 / 계단실
	# 남쪽 칸막이
	for x in [STAIR_S_X.x, STAIR_S_X.y, 18.1, 29.0, 32.6, 36.4, 40.0, 43.6, 47.4]:
		_wall_r(Vector2(x, CW), Vector2(x, SOUTH_OUT))
	# 남쪽 엘리베이터 · EPS/TPS 창고 덩어리: 창고 문 2개는 북쪽 면, 엘리베이터 문은 홀 쪽(서쪽) 면
	_wall_r(Vector2(EV_S.x0, EV_S.z_eps), Vector2(EV_S.x0, SOUTH_OUT))
	_wall_r(Vector2(EV_S.x0, EV_S.z_eps), Vector2(EV_S.x1, EV_S.z_eps), [EPS_DOOR, TPS_DOOR])
	_wall_r(Vector2(EPS_SPLIT, EV_S.z_eps), Vector2(EPS_SPLIT, EV_S.z_car))
	_wall_r(Vector2(EV_S.x0, EV_S.z_car), Vector2(EV_S.x1, EV_S.z_car))


## 실제 좌표로 벽. gaps: 축 정렬 벽은 실제 좌표 구간, 사선 벽은 시작점에서의 실제 거리 구간.
func _wall_r(a: Vector2, b: Vector2, gaps: Array = []) -> void:
	var wg: Array = []
	for g in gaps:
		wg.append([g[0] * MAP_SCALE, g[1] * MAP_SCALE])
	_wall_seg(_wv(a), _wv(b), wg)


## 문 중심을 방 양끝에서 떨어뜨린다: 열린 문짝과 옆벽 사이에 사람이 숨을 자리(HIDE_GAP)가 남게
func _door_x(r: Array, dx: float) -> float:
	var margin := (DOOR_REAL * MAP_SCALE * 0.5 + WALL_T * 0.5 + HIDE_GAP) / MAP_SCALE
	return clampf(dx, r[2] + margin, r[3] - margin)


# ---------------------------------------------------------------- 방 (문, 표지판, 가구, 바닥)

func _build_rooms() -> void:
	for r in NORTH_ROOMS:
		_rect_room(r, -1.0)
	for r in SOUTH_ROOMS:
		_rect_room(r, 1.0)
	_build_restrooms()


func _rect_room(r: Array, s: float) -> void:
	var x0: float = r[2]
	var x1: float = r[3]
	var zfar: float = r[4]
	_floor_rect_r(x0, x1, minf(zfar, s * CW), maxf(zfar, s * CW))
	var origin := _w((x0 + x1) * 0.5, s * CW)
	var short_label: String = r[6] if r.size() > 6 else KIND_LABEL.get(r[1], "")
	var desc: String = KIND_DESC.get(r[1], "")
	if r[0] == "ML311":
		desc = "현재 공석인 교수 연구실"
	elif r[1] == "lab":
		desc = _lab_desc(short_label)
	_register_room(r[0], r[0] + (" · " + short_label if short_label != "" else ""), _map_short(short_label), desc, r[1],
		PackedVector2Array([_w(x0, s * CW), _w(x1, s * CW), _w(x1, zfar), _w(x0, zfar)]))
	var u := Vector2(1, 0)
	var v := Vector2(0, s)
	var w := (x1 - x0) * MAP_SCALE
	var depth := absf(zfar - s * CW) * MAP_SCALE
	var label: String = r[6] if r.size() > 6 else KIND_LABEL.get(r[1], "")
	for dx in r[5]:
		var x := _door_x(r, dx)
		var door_w := DOOR_REAL * MAP_SCALE
		# 경첩은 대피안내도처럼 가까운 옆벽 쪽 → 문을 열면 문짝과 옆벽 사이가 숨는 자리가 된다
		var away := u if x < (x0 + x1) * 0.5 else -u
		var hinge := _w(x, s * CW) - away * (door_w * 0.5 - 0.02)
		_room_door(hinge, away, door_w - 0.05, v, false, r[1] == "server")
		var face := _w(x, s * CW) - v * (WALL_T * 0.5 + 0.02)
		_sign(r[0] + ("\n" + label if label != "" else ""), Vector3(face.x, 2.6, face.y), 0.0 if s < 0 else PI)
		_nav_points.append(Vector3(face.x, 0, face.y) + Vector3(v.x, 0, v.y) * (WALL_T + 1.4))
	match r[1]:
		"lab":
			_furnish_lab(origin, u, v, w, depth)
		"server":
			_furnish_server(origin, u, v, w, depth)
		"pc":
			_furnish_lecture(origin, u, v, w, depth, true)
		"lecture":
			_furnish_lecture(origin, u, v, w, depth, false)
		"prof":
			_furnish_prof(origin, u, v, w, depth)
		"meeting":
			_furnish_meeting(origin, u, v, w, depth)
	_light(Vector3(origin.x, WALL_H - 0.3, origin.y) + Vector3(v.x, 0, v.y) * depth * 0.5,
		Color(0.35, 0.45, 0.7), 0.35, maxf(w, depth) * 0.6)


func _lab_desc(label: String) -> String:
	return label.replace(" 교수 LAB실", " 교수님 담당 LAB실") + " — 연구실·프로젝트 공간"


## 약도에 적을 짧은 이름: "조정기 교수 연구실" → "조정기", "우지영 교수 LAB실 2" → "우지영 LAB 2"
func _map_short(label: String) -> String:
	return label.replace(" 교수 연구실", "").replace(" 교수 LAB실", " LAB")


## 화장실 내부 (대피안내도). 가운데 벽(x = WC_MID)은 _build_walls 의 칸막이가 맡는다.
func _build_restrooms() -> void:
	var at := func(x: float, b: float) -> Vector2: return _w(x, -CW - b)
	# 장애인화장실 두 칸 (잠김)
	for b in WC_BOX_B:
		_wall_r(Vector2(WC_MID - WC_BOX_HALF, -CW - b), Vector2(WC_MID + WC_BOX_HALF, -CW - b))
	# 세면대 사이 설비 공간
	var duct: Vector2 = at.call(WC_MID, 3.9)
	_box(nav_region, Vector3(duct.x, WALL_H * 0.5, duct.y), Vector3(0.96, WALL_H, 1.5), _wall_mat)
	for spec in [["남자화장실", -1.0, WC_OPEN[0]], ["여자화장실", 1.0, WC_OPEN[1]]]:
		var side: float = spec[1]
		var out := Vector2(side, 0)          # 가운데 벽에서 멀어지는 방향 (남: 서쪽, 여: 동쪽)
		# 입구 표지 (복도 쪽)
		var sx: float = (spec[2][0] + spec[2][1]) * 0.5 * MAP_SCALE
		_sign(spec[0], Vector3(sx, 2.6, -CW * MAP_SCALE + WALL_T * 0.5 + 0.02), 0.0)
		# 직진한 뒤 옆으로 꺾어 들어가는 안쪽 문. 경첩은 복도 쪽, 안쪽으로 열린다.
		var wx := WC_MID + side * WC_BOX_HALF
		_wall_r(Vector2(wx, -CW), Vector2(wx, -CW - WC_BOX_B[1]), [[-CW - WC_DOOR_B[1], -CW - WC_DOOR_B[0]]])
		var hinge: Vector2 = at.call(wx, WC_DOOR_B[0])
		_room_door(hinge + Vector2(0, -0.02), Vector2(0, -1), DOOR_REAL * MAP_SCALE - 0.05, out, false)
		_nav_points.append(Vector3(wx * MAP_SCALE + side * 1.3, 0, hinge.y - 0.8))
		_nav_points.append(Vector3(at.call(wx, 5.0).x, 0, at.call(wx, 5.0).y))
		# 장애인화장실 문 (잠김, 미닫이문 모양)
		var acc: Vector2 = at.call(WC_MID + side * 1.0, WC_BOX_B[0])
		_room_door(acc + Vector2(-0.6, WALL_T * 0.5 + 0.04), Vector2(1, 0), 1.2, Vector2(0, -1), true)
		_sign("장애인화장실", Vector3(acc.x, 2.45, acc.y + WALL_T * 0.5 + 0.03), 0.0)
		# 세면대, 거울
		_box(nav_region, Vector3(duct.x + side * 0.73, 0.425, duct.y), Vector3(0.5, 0.85, 1.4), _white_mat)
		_box(_extras, Vector3(duct.x + side * 0.5, 1.5, duct.y), Vector3(0.03, 0.8, 1.2), _window_mat, false)
		# 변기 칸 3개: 남자는 가운데 벽, 여자는 가운데 벽과 바깥 벽 양쪽
		_stalls(WC_MID, side)
		if side > 0.0:
			_stalls(7.6, -1.0)
		else:
			for i in 4:                       # 소변기: 서쪽 벽
				var up: Vector2 = at.call(0.0, 4.5 + i * 0.75)
				_box(nav_region, Vector3(up.x + WALL_T * 0.5 + 0.15, 0.75, up.y), Vector3(0.3, 0.7, 0.4), _white_mat)


## 벽 x 에 붙은 변기 칸 3개. side = 칸이 벽에서 뻗는 방향.
func _stalls(x: float, side: float) -> void:
	var wall := x * MAP_SCALE + side * WALL_T * 0.5
	for i in 3:
		var z := (-CW - WC_STALL_B - i) * MAP_SCALE
		_box(nav_region, Vector3(wall + side * 0.8, 0.95, z), Vector3(1.6, 1.9, 0.05), _white_mat)
		_box(nav_region, Vector3(wall + side * 0.3, 0.22, z - 0.8), Vector3(0.6, 0.44, 0.4), _white_mat)


# ---------------------------------------------------------------- 로비 · 계단실

func _build_lobby_and_stairs() -> void:
	var lx0 := LOBBY_X.x * MAP_SCALE
	var lx1 := LOBBY_X.y * MAP_SCALE
	var lz0 := -CW * MAP_SCALE
	var lz1 := NORTH_OUT * MAP_SCALE
	# 로비 엘리베이터 (작동 안 함): 서쪽 벽 북쪽에 붙은 승강로, 문은 남쪽(복도 쪽)을 본다 (영상 #42 #72)
	var ev0 := _w(LOBBY_EV.x0, LOBBY_EV.z0)
	var ev1 := _w(LOBBY_EV.x1, NORTH_OUT)
	_box(nav_region, Vector3((ev0.x + ev1.x) * 0.5, WALL_H * 0.5, (ev0.y + ev1.y) * 0.5),
		Vector3(ev1.x - ev0.x, WALL_H, absf(ev1.y - ev0.y)), _ev_mat)
	var evx := (ev0.x + ev1.x) * 0.5
	_box(_extras, Vector3(evx, 1.1, ev0.y + 0.03), Vector3(1.6, 2.2, 0.05), _metal_mat, false)
	_sign("엘리베이터\n(점검 중)", Vector3(evx, 2.5, ev0.y + 0.06), 0.0)
	_extinguisher(Vector2(ev1.x - 0.3, ev0.y + 0.3))

	# VR 체험 코너 (영상 #43~#52 #64 #72): 북쪽 창가, 엘리베이터 바로 동쪽.
	# 주황 칸막이 펜스가 ㄱ자(남쪽 + 동쪽)로 막고, 엘리베이터 쪽(서쪽)이 트여 들어갈 수 있다.
	var fx0 := ev1.x + 1.3
	var fx1 := fx0 + 3.4
	var fz_back := lz1 + WALL_T * 0.5
	var fz_front := lz1 + 3.4
	var fence_h := 1.2
	_fence(Vector3((fx0 + fx1) * 0.5, 0, fz_front), Vector3(fx1 - fx0, fence_h, 0.06))   # 남쪽 펜스
	_fence(Vector3(fx1, 0, (fz_back + fz_front) * 0.5), Vector3(0.06, fence_h, fz_front - fz_back))  # 동쪽 펜스
	# 체험용 의자(레이싱 시트형): 동쪽 컴퓨터를 본다
	var vr := Vector2(fx0 + 1.0, (fz_back + fz_front) * 0.5)
	_box(nav_region, Vector3(vr.x, 0.15, vr.y), Vector3(1.5, 0.3, 1.0), _rack_mat)                   # 받침 프레임
	_box(nav_region, Vector3(vr.x, 0.55, vr.y), Vector3(0.7, 0.5, 0.7), _seat_mat)                   # 좌석
	_box(_extras, Vector3(vr.x - 0.33, 1.15, vr.y), Vector3(0.14, 1.0, 0.7), _seat_mat, false)       # 등받이 (서쪽)
	_box(_extras, Vector3(vr.x + 0.55, 0.8, vr.y), Vector3(0.1, 0.12, 0.5), _metal_mat, false)       # 핸들 거치대
	_box(_extras, Vector3(vr.x - 0.05, 1.5, vr.y), Vector3(0.18, 0.12, 0.22), _white_mat, false)     # VR 헤드셋
	# 컴퓨터 데스크: 동쪽 펜스에 붙어 서쪽(의자)을 본다. 큰 모니터 + 큰 본체
	var dx := fx1 - 0.4
	_box(nav_region, Vector3(dx, 0.375, vr.y), Vector3(0.6, 0.75, 1.6), _desk_mat)
	_box(_extras, Vector3(dx - 0.05, 1.15, vr.y), Vector3(0.05, 0.6, 1.0), _screen_mat, false)
	_box(_extras, Vector3(dx, 1.0, vr.y + 0.6), Vector3(0.5, 0.5, 0.25), _rack_mat, false)
	_sign("VR 체험", Vector3((fx0 + fx1) * 0.5, 1.45, fz_front + 0.05), 0.0)

	# 펜스와 계단실 문 사이 (영상 #45 #50~#52): 사무용 의자 여러 개와 작은 학생용 책상
	var px := (fx1 + lx1) * 0.5
	for k in 2:
		_chair(Vector2(px - 0.45, fz_back + 0.8 + k * 0.9), PI / 2)
		_chair(Vector2(px + 0.45, fz_back + 0.8 + k * 0.9), -PI / 2)
	_box(nav_region, Vector3(px, 0.36, fz_back + 2.6), Vector3(0.6, 0.72, 0.45), _desk_mat)      # 학생용 책상
	_chair(Vector2(px, fz_back + 3.1), PI)
	# 북쪽 벽 창문
	_window(Vector3((ev1.x + lx1) * 0.5, 1.7, lz1 + WALL_T * 0.5 + 0.02), lx1 - ev1.x - 0.6, 0.0)

	# 동쪽 벽 화이트보드 (계단실 문 남쪽, 영상 #44 #46)
	_box(_extras, Vector3(lx1 - WALL_T * 0.5 - 0.03, 1.5, lz0 - 3.6), Vector3(0.05, 1.2, 3.0), _white_mat, false)
	# 서쪽 벽: 학과 게시판 + 붙박이 책장 (영상 #47 #70~#71), 그 위 학과 이름
	var wx := lx0 + WALL_T * 0.5
	_box(_extras, Vector3(wx + 0.03, 1.4, lz0 - 2.4), Vector3(0.05, 1.3, 2.2), _board_mat, false)
	_box(_extras, Vector3(wx + 0.06, 2.12, lz0 - 2.4), Vector3(0.08, 0.06, 2.4), _white_mat, false)
	_builtin_shelf(Vector3(wx + 0.2, 0, lz0 - 5.2), Vector2(0.4, 2.2), PI / 2)
	_sign("SCH PRIME\n빅데이터공학과", Vector3(wx + 0.05, 2.45, lz0 - 2.4), PI / 2)
	# 학과 표지
	_sign("SCH 미디어랩스관 3층\nAI·빅데이터학과", Vector3((lx0 + lx1) * 0.5, 2.3, lz1 + WALL_T * 0.5 + 0.03), 0.0)
	_register_room("LOBBY", "학과 로비", "로비", "학과 로비 — 게시판, VR 체험 코너, 엘리베이터", "lobby",
		PackedVector2Array([Vector2(lx0, lz0), Vector2(lx1, lz0), Vector2(lx1, lz1), Vector2(lx0, lz1)]))
	_nav_points.append(Vector3((lx0 + lx1) * 0.5, 0, lz0 - 2.0))

	# 북쪽 계단실 (시작 지점): 동쪽 절반에 계단(장식, 막힘)
	var sx0 := STAIR_N.x0 * MAP_SCALE
	var sx1 := STAIR_N.x1 * MAP_SCALE
	var sz0 := STAIR_N.z0 * MAP_SCALE
	var sz1 := STAIR_N.z1 * MAP_SCALE
	for i in 6:
		var h := 0.18 * (i + 1)
		_box(nav_region, Vector3(sx1 - 0.6 - i * 0.45, h * 0.5, (sz0 + sz1) * 0.5 + 0.9), Vector3(0.45, h, 2.2), _wall_mat)
	_box(nav_region, Vector3(sx1 - 2.0, 0.5, (sz0 + sz1) * 0.5 - 0.4), Vector3(3.2, 1.0, 0.06), _metal_mat)  # 난간
	_sign("3F", Vector3(sx0 + WALL_T * 0.5 + 0.03, 2.4, (sz0 + sz1) * 0.5 + 1.2), PI / 2)
	_nav_points.append(Vector3(sx0 + 1.5, 0, START_DOOR_Z.x * MAP_SCALE + 0.8))
	# 로비 문 (경첩 = 남쪽 끝, 북쪽으로 뻗고, 로비 쪽(-x)으로 열린다)
	var door := StaticBody3D.new()
	door.set_script(StartDoorScript)
	door.name = "StartDoor"
	door.open_angle_deg = 95.0   # PI 에서 +95° → 로컬 +z 가 -x(로비)를 향한다
	door.rotation.y = PI         # 로컬 +z 가 -z(북쪽)를 향하게
	door.position = Vector3(sx0, 0.0, START_DOOR_Z.y * MAP_SCALE - 0.02)
	door.size = Vector3(0.08, DOOR_H, (START_DOOR_Z.y - START_DOOR_Z.x) * MAP_SCALE - 0.05)
	doors_root.add_child(door)
	_sign("로비 ←", Vector3(sx0 + WALL_T * 0.5 + 0.03, 2.55, START_DOOR_Z.x * MAP_SCALE + 0.8), PI / 2)

	# 로비 남서쪽 모서리 기둥 (영상)
	_box(nav_region, Vector3(lx0 + 0.3, WALL_H * 0.5, lz0 - 0.3), Vector3(0.6, WALL_H, 0.6), _wall_mat)
	# 로비 맞은편 남쪽 복도 벽의 사물함 (영상: ML314·ML313 앞, 두 강의실 문 사이는 비움)
	for run in [[9.6, 16.0], [20.4, 26.8]]:
		var lx: float = run[0]
		while lx + 0.8 <= run[1] + 0.01:
			_box(nav_region, Vector3((lx + 0.4) * MAP_SCALE, 0.9, CW * MAP_SCALE - WALL_T * 0.5 - 0.25), Vector3(0.8 * MAP_SCALE - 0.04, 1.8, 0.45), _locker_mat)
			lx += 0.8


# ---------------------------------------------------------------- 서쪽 홀 · 사선 날개

func _build_hall_and_wing() -> void:
	var d := _diag_d()
	var n := _diag_n()
	var s1 := _diag_s1()
	var s2 := _diag_s2()
	var a: Vector2 = ML315[0]
	var b: Vector2 = ML315[1]
	var c: Vector2 = ML315[2]
	var dd: Vector2 = ML315[3]
	var e: Vector2 = ML315[4]
	var g := ML316_G
	var f := e + (g - a)                 # ML316 의 바깥 모서리
	var wide := DOOR_REAL + 0.4          # 사선 벽 출입구는 넓게 (네비메시 격자)

	# 사선 복도 북동쪽 벽 (홀 북쪽 경계는 본 복도 북쪽 벽이 이어서 막는다)
	_wall_r(HALL_NW, s2)
	# 막힘: 여기서부터 다른 학과 구역 (ML317 ~ ML328)
	_wall_r(s2, s1)
	var mid := (s1 + s2) * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 10:
		var p := _wv(mid - d * rng.randf_range(0.3, 1.0) + n * rng.randf_range(-1.1, 1.1))
		var sz := Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.4, 1.6), rng.randf_range(0.5, 1.2))
		var body := _box(nav_region, Vector3(p.x, sz.y * 0.5, p.y), sz, _debris_mat)
		body.rotation.y = rng.randf_range(0, PI)
	var warn := _wv(mid) - _wv(d).normalized() * (WALL_T * 0.5 + 0.03)
	_sign("출입 금지\n여기서부터 다른 학과 구역\n(ML317 ~ ML328)", Vector3(warn.x, 2.2, warn.y), _face_rot(-d))
	# 사선 복도 북동쪽 벽의 ML328 (다른 학과, 잠김)
	var t328 := HALL_NW + d * ML328_DOOR_T
	var f328 := _wv(t328) - _wv(n).normalized() * (WALL_T * 0.5 + 0.04)
	_room_door(f328 - _wv(d).normalized() * 0.5, _wv(d).normalized(), 1.0, _wv(n).normalized(), true)
	_sign("ML328\n(다른 학과)", Vector3(f328.x, 2.6, f328.y), _face_rot(-n))

	# 사선 복도 남서쪽 벽 = ML316 의 복도 쪽 벽 (S1 → A), ML316 출입구
	var door316 := DIAG_PAST_G + ML316_DOOR_FROM_G
	_wall_r(s1, a, [[door316 - wide * 0.5, door316 + wide * 0.5]])
	var dir_sa := (a - s1).normalized()
	var hinge316 := _wv(s1 + dir_sa * (door316 - wide * 0.5)) + _wv(dir_sa).normalized() * 0.02
	_room_door(hinge316, _wv(dir_sa).normalized(), wide * MAP_SCALE - 0.05, _wv(-n).normalized(), false)
	var face316 := _wv(s1 + dir_sa * door316) + _wv(n).normalized() * (WALL_T * 0.5 + 0.02)
	_sign("ML316\n" + ML316_LABEL, Vector3(face316.x, 2.6, face316.y), _face_rot(n))
	_nav_points.append(Vector3(face316.x, 0, face316.y) - Vector3(n.x, 0, n.y).normalized() * (WALL_T + 1.6))
	# ML316 나머지 벽
	_wall_r(a, e)
	_wall_r(e, f)
	_wall_r(f, g)
	_floor_poly_r(PackedVector2Array([g, a, e, f]))
	_register_room("ML316", "ML316 · " + ML316_LABEL, _map_short(ML316_LABEL), _lab_desc(ML316_LABEL) + ". 우리 학과 구역의 마지막 방", "lab",
		PackedVector2Array([_wv(g), _wv(a), _wv(e), _wv(f)]))
	var o316 := _wv((g + a) * 0.5)
	# 옆벽(A→E)이 복도 벽과 직각이 아니다(약 96도) → 가구는 옆벽 방향에 맞춘다. 안 그러면 책상이 벽에 박힌다.
	var v316 := (e - a).normalized()
	var u316 := Vector2(-v316.y, v316.x)
	if u316.dot(dir_sa) < 0.0:
		u316 = -u316
	_furnish_lab(o316, u316, v316, absf((a - g).dot(u316)) * MAP_SCALE, a.distance_to(e) * MAP_SCALE)
	_light(Vector3(o316.x, WALL_H - 0.3, o316.y) + Vector3(-n.x, 0, -n.y).normalized() * 4.0, Color(0.35, 0.45, 0.7), 0.35, 7.0)

	# ML315 학회실: A→B 벽에 출입구
	var ab := (b - a).normalized()
	_wall_r(a, b, [[ML315_DOOR_FROM_A - wide * 0.5, ML315_DOOR_FROM_A + wide * 0.5]])
	_wall_r(b, c)
	_wall_r(dd, e)
	_floor_poly_r(PackedVector2Array(ML315))
	var p315 := PackedVector2Array()
	for v in ML315:
		p315.append(_wv(v))
	_register_room("ML315", "ML315 · 학회실", "학회실", "학회실 — 학생 학회·동아리 활동 공간", "acad", p315)
	var into315 := Vector2(-ab.y, ab.x) if Vector2(-ab.y, ab.x).dot(dd - a) > 0.0 else Vector2(ab.y, -ab.x)
	var hinge315 := _wv(a + ab * (ML315_DOOR_FROM_A - wide * 0.5)) + _wv(ab).normalized() * 0.02
	_room_door(hinge315, _wv(ab).normalized(), wide * MAP_SCALE - 0.05, _wv(into315).normalized(), false)
	var face315 := _wv(a + ab * ML315_DOOR_FROM_A) - _wv(into315).normalized() * (WALL_T * 0.5 + 0.02)
	_sign("ML315\n학회실", Vector3(face315.x, 2.6, face315.y), _face_rot(-into315))
	_nav_points.append(Vector3(face315.x, 0, face315.y) + Vector3(into315.x, 0, into315.y).normalized() * (WALL_T + 1.6))
	var t := _w(-4.3, 5.6)
	_box(nav_region, Vector3(t.x, 0.375, t.y), Vector3(3.2, 0.75, 1.0), _desk_mat)                 # 회의 탁자
	for k in [-1.0, 0.0, 1.0]:
		for side in [-1.0, 1.0]:
			_box(nav_region, Vector3(t.x + k * 1.0, 0.45, t.y + side * 0.85), Vector3(0.45, 0.9, 0.45), _rack_mat)
	_light(Vector3(t.x, WALL_H - 0.3, t.y), Color(0.35, 0.45, 0.7), 0.5, 9.0)

	# EPS·TPS 창고: 좁은 문(괴물은 못 들어옴) → 숨는 곳
	for spec in [["EPS", EV_S.x0, EPS_SPLIT, EPS_DOOR], ["TPS", EPS_SPLIT, EV_S.x1, TPS_DOOR]]:
		_floor_rect_r(spec[1], spec[2], EV_S.z_eps, EV_S.z_car)
		var dx0: float = spec[3][0] * MAP_SCALE
		var dx1: float = spec[3][1] * MAP_SCALE
		var hz := EV_S.z_eps * MAP_SCALE
		_room_door(Vector2(dx0 + 0.02, hz), Vector2(1, 0), dx1 - dx0 - 0.05, Vector2(0, 1), false)
		_sign(spec[0] + "\n(청소도구)", Vector3((dx0 + dx1) * 0.5, 2.6, hz - WALL_T * 0.5 - 0.02), PI)
		var cx: float = (spec[1] + spec[2]) * 0.5 * MAP_SCALE
		var cz1 := EV_S.z_car * MAP_SCALE - WALL_T * 0.5
		_box(nav_region, Vector3(cx, 0.9, cz1 - 0.25), Vector3(1.2, 1.8, 0.4), _shelf_mat)          # 선반
		_box(_extras, Vector3(cx + 0.4, 0.2, cz1 - 1.0), Vector3(0.35, 0.4, 0.35), _counter_mat, false)  # 양동이
		_box(_extras, Vector3(cx - 0.4, 0.7, cz1 - 0.8), Vector3(0.04, 1.4, 0.04), _white_mat, false)    # 대걸레

	# 홀: 기둥, 남쪽 계단(잠김), 정수기·책장 (영상)
	var pl := _wv(PILLAR)
	_box(nav_region, Vector3(pl.x, WALL_H * 0.5, pl.y), Vector3(0.8, WALL_H, 0.8), _wall_mat)
	# 남쪽 엘리베이터: 화재 시 사용 금지 (홀 쪽 면에 닫힌 문)
	var evz := (EV_S.z_car + SOUTH_OUT) * 0.5 * MAP_SCALE
	var evx := EV_S.x0 * MAP_SCALE - WALL_T * 0.5 - 0.03
	_box(_extras, Vector3(evx, 1.1, evz), Vector3(0.05, 2.2, 1.6), _metal_mat, false)
	_sign("엘리베이터\n화재 시 사용 금지", Vector3(evx - 0.02, 2.6, evz), -PI / 2)
	# 홀 남쪽 창가 (영상 #93~#98): 기둥, 정수기·휴지통, 창틀 화분, 엘리베이터 옆 소화기
	var sw := SOUTH_OUT * MAP_SCALE - WALL_T * 0.5
	var col_x := EV_S.x0 * MAP_SCALE - 1.0
	_box(nav_region, Vector3(col_x, WALL_H * 0.5, sw - 0.4), Vector3(0.8, WALL_H, 0.8), _wall_mat)   # 창가 기둥
	_box(nav_region, Vector3(col_x - 1.0, 0.65, sw - 0.25), Vector3(0.35, 1.3, 0.35), _white_mat)    # 정수기
	_box(nav_region, Vector3(col_x - 1.5, 0.35, sw - 0.2), Vector3(0.25, 0.7, 0.25), _metal_mat)     # 휴지통
	_window(Vector3((ML315[2].x * MAP_SCALE + col_x - 0.4) * 0.5, 1.7, sw + 0.02), col_x - 0.4 - ML315[2].x * MAP_SCALE - 0.4, 0.0, true)
	_extinguisher(Vector2(EV_S.x0 * MAP_SCALE - WALL_T * 0.5 - 0.15, SOUTH_OUT * MAP_SCALE - 1.6))
	# ML315 동쪽 벽(홀 쪽): 흰 붙박이 책장 + 화분, 포스터 (영상 #93 #95 #98)
	var ex := ML315[1].x * MAP_SCALE + WALL_T * 0.5
	for k in 2:
		_builtin_shelf(Vector3(ex + 0.2, 0, (ML315[1].y + 1.4 + k * 1.6) * MAP_SCALE), Vector2(0.4, 2.2), -PI / 2, true)
	_box(_extras, Vector3(ex + 0.03, 1.5, (ML315[2].y - 0.9) * MAP_SCALE), Vector3(0.05, 1.2, 1.6), _board_mat, false)  # 포스터 게시판
	_box(nav_region, Vector3(ex + 0.25, 0.45, (ML315[1].y + 0.6) * MAP_SCALE), Vector3(0.5, 0.9, 1.4), _cabinet_mat)    # 낮은 수납장
	_nav_points.append(Vector3(_w(0.8, 4.5).x, 0, _w(0.8, 4.5).y))
	_nav_points.append(Vector3(_wv(mid - d * 2.0 + n * 0.0).x, 0, _wv(mid - d * 2.0).y))


## 표지판·문짝이 normal 방향(2D, x-z)을 바라보게 하는 y 회전. Label3D 앞면은 +z.
func _face_rot(normal: Vector2) -> float:
	return atan2(normal.x, normal.y)


# ---------------------------------------------------------------- 탈출 · 터미널 · 조명

## 탈출: 남쪽 비상계단 문 (대피안내도의 비상구). 노드 3개를 정제하면 열린다.
func _place_gate_and_exit() -> void:
	var door := DoorScene.instantiate()
	door.required_nodes = TOTAL_NODES
	door.is_main_gate = true
	var gx: float = (STAIR_S_DOOR[0] + STAIR_S_DOOR[1]) * 0.5 * MAP_SCALE
	var gz := CW * MAP_SCALE
	door.size = Vector3(0.3, WALL_H, (STAIR_S_DOOR[1] - STAIR_S_DOOR[0]) * MAP_SCALE + 0.1)
	doors_root.add_child(door)
	door.position = Vector3(gx, 0, gz)
	door.rotation.y = PI / 2   # 문짝 폭이 복도 방향(x)을 따르게
	var face := gz - WALL_T * 0.5 - 0.03
	var exit_mat := _mat(Color(0.05, 0.4, 0.15), 0.5)
	exit_mat.emission_enabled = true
	exit_mat.emission = Color(0.1, 0.9, 0.3)
	exit_mat.emission_energy_multiplier = 1.5
	_box(_extras, Vector3(gx, 2.72, face - 0.03), Vector3(0.9, 0.3, 0.05), exit_mat, false)   # 초록 비상구 등
	_sign("비상구\n(노드 3개 정제 시 열림)", Vector3(gx, 2.35, face - 0.06), PI)
	# 계단실 안: 아래층으로 내려가는 계단 (장식)
	var sx0 := STAIR_S_X.x * MAP_SCALE
	var sx1 := STAIR_S_X.y * MAP_SCALE
	for i in 6:
		var h := 0.18 * (i + 1)
		_box(nav_region, Vector3((sx0 + sx1) * 0.5 + 0.7, h * 0.5, SOUTH_OUT * MAP_SCALE - 0.6 - i * 0.45), Vector3(sx1 - sx0 - 1.6, h, 0.45), _wall_mat)
	_light(Vector3((sx0 + sx1) * 0.5, WALL_H - 0.3, EXIT_POS.z), Color(0.2, 0.9, 0.4), 0.6, 6.0)
	var area := Area3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, WALL_H, 1.6)
	col.shape = shape
	area.add_child(col)
	_extras.add_child(area)
	area.position = Vector3(EXIT_POS.x, WALL_H * 0.5, EXIT_POS.z)
	if not Engine.is_editor_hint():
		area.body_entered.connect(_on_exit_entered)
	_nav_points.append(Vector3(EXIT_POS.x, 0, EXIT_POS.z))


func _on_exit_entered(body: Node3D) -> void:
	if body == GameManager.player:
		GameManager.win()


func _place_terminals() -> void:
	# 노드 1: ML303 서버실 안쪽(북쪽) 벽
	var t1 := _w((STAIR_N.x0 + STAIR_N.x1) * 0.5, STAIR_N.z0)
	_terminal(Vector3(t1.x, 0, t1.y + WALL_T * 0.5 + 0.35), Vector3(0, 0, 1), 1, Terminal.Mode.SEQUENCE)
	# 노드 2: ML314 강의실 칠판 앞 (서쪽 벽)
	var t2 := _w(7.4, (CW + SOUTH_OUT) * 0.5)
	_terminal(Vector3(t2.x + WALL_T * 0.5 + 0.35, 0, t2.y), Vector3(1, 0, 0), 2, Terminal.Mode.PATTERN)
	# 노드 3: ML315 학회실 남쪽 벽
	var t3 := _w(-4.0, SOUTH_OUT)
	_terminal(Vector3(t3.x, 0, t3.y - WALL_T * 0.5 - 0.35), Vector3(0, 0, -1), 3, Terminal.Mode.SEQUENCE)


func _terminal(pos: Vector3, face_dir: Vector3, index: int, mode: int) -> void:
	var t := TerminalScene.instantiate()
	t.node_index = index
	t.mode = mode
	t.title = "SERVER NODE %02d" % index
	nav_region.add_child(t)
	t.global_position = pos
	t.look_at(pos + face_dir, Vector3.UP)


func _place_lights() -> void:
	var red := Color(0.8, 0.12, 0.12)
	var blue := Color(0.35, 0.45, 0.7)
	var x := 2.5
	while x < EAST_END * MAP_SCALE:
		_light(Vector3(x, WALL_H - 0.3, 0), red, 0.6, 8.0)
		x += 8.0
	var lobby := _w((LOBBY_X.x + LOBBY_X.y) * 0.5, NORTH_OUT * 0.5)
	_light(Vector3(lobby.x, WALL_H - 0.3, lobby.y), blue, 0.6, 10.0)
	var st := _w((STAIR_N.x0 + STAIR_N.x1) * 0.5, (STAIR_N.z0 + STAIR_N.z1) * 0.5)
	_light(Vector3(st.x, WALL_H - 0.3, st.y), Color(0.9, 0.85, 0.7), 0.4, 6.0)
	var hall := _w(0.0, 3.5)
	_light(Vector3(hall.x, WALL_H - 0.3, hall.y), blue, 0.5, 10.0)
	var dm := _wv((ML315[0] + _diag_s2()) * 0.5)
	_light(Vector3(dm.x, WALL_H - 0.3, dm.y), red, 0.6, 8.0)


func _light(pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	_extras.add_child(light)
	light.position = pos


# ---------------------------------------------------------------- 가구 (방 안 좌표계)
# origin = 복도 쪽 벽 중심선의 가운데, u = 벽을 따라, v = 방 안쪽. a = u 방향 거리, b = 안쪽 깊이 (월드 m)

func _lb(origin: Vector2, u: Vector2, v: Vector2, a: float, b: float, y_bottom: float, size: Vector3, mat: Material, collide := true) -> Node3D:
	var p: Vector2 = origin + u * a + v * b
	var body := _box(nav_region if collide else _extras, Vector3(p.x, y_bottom + size.y * 0.5, p.y), size, mat, collide)
	body.rotation.y = atan2(-u.y, u.x)
	return body


## 강의실·PC실: 칠판은 학회실(서쪽)을 보는 벽 = -u 쪽. 책상 줄은 칠판을 본다. 출입구 앞 2.5m 는 비운다.
func _furnish_lecture(origin: Vector2, u: Vector2, v: Vector2, w: float, depth: float, pc: bool) -> void:
	var a_board := -w * 0.5 + WALL_T * 0.5 + 0.03
	_lb(origin, u, v, a_board, depth * 0.5, 0.9, Vector3(0.05, 1.2, minf(5.0, depth - 3.0)), _board_mat, false)
	_lb(origin, u, v, a_board + 0.06, depth * 0.5, 0.86, Vector3(0.12, 0.04, minf(5.0, depth - 3.0)), _desk_mat, false)
	var inner := depth - WALL_T
	var aisle := 1.8
	var block := (inner - aisle - 2.0 * 1.5) * 0.5
	var a := -w * 0.5 + 3.2
	while a <= w * 0.5 - 3.2:
		for k in [-1.0, 1.0]:
			var b: float = depth * 0.5 + k * (aisle * 0.5 + block * 0.5)
			_lb(origin, u, v, a, b, 0.0, Vector3(0.7, 0.75, block), _desk_mat)
			if pc:
				var count := int(block / 1.2)
				for m in count:
					var bm: float = b - block * 0.5 + 0.6 + m * 1.2
					_lb(origin, u, v, a + 0.18, bm, 0.79, Vector3(0.05, 0.34, 0.5), _screen_mat, false)
		a += 2.4


## 랩실: 양쪽 벽에 책상 3개씩, 책상마다 모니터·키보드·본체.
func _furnish_lab(origin: Vector2, u: Vector2, v: Vector2, w: float, depth: float) -> void:
	for side in [-1.0, 1.0]:
		var a_desk: float = side * (w * 0.5 - WALL_T * 0.5 - 0.35)
		for i in 3:
			var b: float = depth * (0.36 + i * 0.22)
			_lb(origin, u, v, a_desk, b, 0.0, Vector3(0.7, 0.75, 1.6), _desk_mat)
			_lb(origin, u, v, a_desk + side * 0.18, b, 0.79, Vector3(0.05, 0.36, 0.55), _screen_mat, false)
			_lb(origin, u, v, a_desk - side * 0.12, b, 0.75, Vector3(0.16, 0.02, 0.45), _rack_mat, false)
			_lb(origin, u, v, a_desk + side * 0.12, b - 0.6, 0.75, Vector3(0.4, 0.42, 0.18), _rack_mat, false)


## 서버실: 양쪽 벽에 서버 랙, 노드 터미널은 안쪽 벽 가운데 (_place_terminals).
func _furnish_server(origin: Vector2, u: Vector2, v: Vector2, w: float, depth: float) -> void:
	for side in [-1.0, 1.0]:
		for f in [0.56, 0.8]:      # 앞쪽은 문 뒤로 들어갈 길
			_lb(origin, u, v, side * (w * 0.5 - WALL_T * 0.5 - 0.5), depth * f, 0.0, Vector3(0.9, 2.2, 1.6), _rack_mat)
	for k in [-1.0, 1.0]:
		_lb(origin, u, v, k * 1.6, depth * 0.55, 0.0, Vector3(0.9, 2.2, 1.6), _rack_mat)


## 교수연구실: 문 앞 접객 탁자, 가운데 책장(안쪽 데스크를 가림, 한쪽으로 돌아 들어감), 안쪽 교수 데스크.
func _furnish_prof(origin: Vector2, u: Vector2, v: Vector2, w: float, depth: float) -> void:
	var inner_half := w * 0.5 - WALL_T * 0.5
	_lb(origin, u, v, 0.4, depth * 0.28, 0.0, Vector3(1.4, 0.45, 0.7), _desk_mat)
	var shelf_len := minf(3.8, w - 2.0)
	var shelf_a := -inner_half + shelf_len * 0.5
	_lb(origin, u, v, shelf_a, depth * 0.55, 0.0, Vector3(shelf_len, 2.0, 0.4), _shelf_mat)
	for k in 4:
		_lb(origin, u, v, shelf_a, depth * 0.55 - 0.21, 0.25 + k * 0.45, Vector3(shelf_len - 0.2, 0.3, 0.02), _book_mat, false)
	_lb(origin, u, v, -0.6, depth - WALL_T * 0.5 - 0.35, 0.0, Vector3(1.8, 0.75, 0.6), _desk_mat)
	_lb(origin, u, v, -0.6, depth - WALL_T * 0.5 - 0.5, 0.79, Vector3(0.55, 0.36, 0.05), _screen_mat, false)


## 회의실: 길쭉한 탁자(방 깊이 방향)와 양쪽 의자.
func _furnish_meeting(origin: Vector2, u: Vector2, v: Vector2, w: float, depth: float) -> void:
	var b_mid := depth * 0.55
	_lb(origin, u, v, 0.0, b_mid, 0.0, Vector3(1.0, 0.75, 3.6), _desk_mat)
	for k in [-1.0, 0.0, 1.0]:
		for side in [-1.0, 1.0]:
			_lb(origin, u, v, side * 0.85, b_mid + k * 1.1, 0.0, Vector3(0.45, 0.85, 0.45), _rack_mat)


# ---------------------------------------------------------------- 학습: 약도 데이터 · 방 도감 · 약도 쪽지

## 방 하나를 약도와 방 도감에 등록하고, 들어가면 알려 줄 감지 영역을 만든다 (poly: 월드 x-z, 볼록 다각형)
func _register_room(id: String, title: String, short: String, desc: String, kind: String, poly: PackedVector2Array) -> void:
	_map_rooms.append({"id": id, "title": title, "short": short, "desc": desc, "kind": kind, "poly": poly})
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.name = "Room_" + id
	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	var c := Vector2.ZERO
	for v in poly:
		c += v
	c /= poly.size()
	for v in poly:
		var inner := v + (c - v).normalized() * 0.3   # 벽 두께만큼 안쪽으로
		pts.append(Vector3(inner.x, 0.2, inner.y))
		pts.append(Vector3(inner.x, 2.2, inner.y))
	shape.points = pts
	col.shape = shape
	area.add_child(col)
	_extras.add_child(area)
	area.body_entered.connect(func(body: Node3D):
		if body == GameManager.player:
			GameManager.enter_room(id, title, desc))


## 약도 화면이 그릴 데이터 (월드 x-z 좌표)
func map_data() -> Dictionary:
	var s1 := _wv(_diag_s1())
	var s2 := _wv(_diag_s2())
	var d := _wv(_diag_d()).normalized()
	var n := _wv(_diag_n()).normalized()
	var other := PackedVector2Array([s1 - n * 9.0, s2 + n * 9.0, s2 + n * 9.0 + d * 26.0, s1 - n * 9.0 + d * 26.0])
	return {
		"rooms": _map_rooms,
		"floors": _map_floors,
		"other": other,
		"exit": Vector2(EXIT_POS.x, EXIT_POS.z),
		"start": Vector2(START_POS.x, START_POS.z),
	}


## 북쪽 계단실 로비 문 옆 작은 받침대 위의 3층 약도 쪽지 (E 로 주우면 [M] 약도)
func _place_map_note() -> void:
	var note := StaticBody3D.new()
	note.set_script(MapNoteScript)
	note.name = "MapNote"
	var stand := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.5, 1.0, 0.4)
	stand.mesh = sb
	stand.material_override = _desk_mat
	stand.position = Vector3(0, 0.5, 0)
	note.add_child(stand)
	var paper := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.32, 0.01, 0.24)
	paper.mesh = pb
	var pm := _mat(Color(0.9, 0.88, 0.8), 0.9)
	pm.emission_enabled = true
	pm.emission = Color(0.4, 0.38, 0.3)
	pm.emission_energy_multiplier = 0.5
	paper.material_override = pm
	paper.position = Vector3(0, 1.01, 0)
	paper.rotation.y = 0.3
	note.add_child(paper)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 1.05, 0.4)
	col.shape = shape
	col.position = Vector3(0, 0.52, 0)
	note.add_child(col)
	_extras.add_child(note)
	note.position = Vector3(STAIR_N.x0 * MAP_SCALE + WALL_T * 0.5 + 0.45, 0, START_DOOR_Z.x * MAP_SCALE - 0.6)

# ---------------------------------------------------------------- 디테일 도우미 (영상 참조)

## 유리벽 (실제 좌표). 강철 프레임 기둥을 일정 간격으로 세우고, 출입구 위는 유리 인방.
func _glass_wall_r(a: Vector2, b: Vector2, gaps: Array = []) -> void:
	var wa := _wv(a)
	var wb := _wv(b)
	var length := wa.distance_to(wb)
	var dir := (wb - wa) / length
	var rot := atan2(-dir.y, dir.x)
	var cuts: Array = []
	for g in gaps:
		cuts.append([g[0] * MAP_SCALE - wa.x, g[1] * MAP_SCALE - wa.x])
	var cur := 0.0
	var pieces: Array = []
	for c in cuts:
		pieces.append([cur, c[0]])
		var lc: Vector2 = wa + dir * ((c[0] + c[1]) * 0.5)
		var lintel := _box(nav_region, Vector3(lc.x, (DOOR_H + WALL_H) * 0.5, lc.y), Vector3(c[1] - c[0], WALL_H - DOOR_H, 0.08), _glass_mat)
		lintel.rotation.y = rot
		cur = c[1]
	pieces.append([cur, length])
	for p in pieces:
		var l: float = p[1] - p[0]
		if l < 0.02:
			continue
		var c2: Vector2 = wa + dir * ((p[0] + p[1]) * 0.5)
		var pane := _box(nav_region, Vector3(c2.x, WALL_H * 0.5, c2.y), Vector3(l, WALL_H, 0.08), _glass_mat)
		pane.rotation.y = rot
	var s := 0.0
	var posts: Array = []
	while s <= length + 0.01:
		if not cuts.any(func(c): return s > c[0] - 0.3 and s < c[1] + 0.3):   # 문 앞에는 기둥을 세우지 않는다
			posts.append(s)
		s += 1.5
	for c in cuts:
		posts.append_array(c)
	for q in posts:
		var pp: Vector2 = wa + dir * q
		_box(_extras, Vector3(pp.x, WALL_H * 0.5, pp.y), Vector3(0.08, WALL_H, 0.12), _metal_mat, false)
	var mid := (wa + wb) * 0.5
	_box(_extras, Vector3(mid.x, 0.06, mid.y), Vector3(length, 0.12, 0.12), _metal_mat, false)   # 아래 프레임
	_sign("SCH 미디어랩스 PRIME · 빅데이터공학과", Vector3(mid.x + 1.5, 1.0, mid.y + 0.06), 0.0)


## 주황 칸막이 펜스 (아래 흰 패널 + 위 주황 띠)
func _fence(center: Vector3, size: Vector3) -> void:
	_box(nav_region, Vector3(center.x, size.y * 0.35, center.z), Vector3(size.x, size.y * 0.7, size.z), _white_mat)
	_box(_extras, Vector3(center.x, size.y * 0.85, center.z), Vector3(size.x + 0.01, size.y * 0.3, size.z + 0.01), _counter_mat, false)


## 사무용 의자 (월드 x-z, yaw = 의자가 보는 방향 회전)
func _chair(p: Vector2, yaw: float) -> void:
	var seat := _box(nav_region, Vector3(p.x, 0.25, p.y), Vector3(0.5, 0.5, 0.5), _seat_mat)
	seat.rotation.y = yaw
	var back := _box(_extras, Vector3(p.x, 0.8, p.y) + Vector3(sin(yaw), 0, cos(yaw)) * -0.22, Vector3(0.48, 0.6, 0.06), _seat_mat, false)
	back.rotation.y = yaw


## 흰 붙박이 책장 (월드 위치, size = (깊이, 높이), yaw: 앞면이 보는 방향 회전). plants = 위 칸 화분
func _builtin_shelf(pos: Vector3, size: Vector2, yaw: float, plants := false) -> void:
	var body := _box(nav_region, Vector3(pos.x, size.y * 0.5, pos.z), Vector3(1.4, size.y, size.x), _white_mat)
	body.rotation.y = yaw
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	for k in 3:
		var stack := _box(_extras, Vector3(pos.x, 0.5 + k * 0.6, pos.z) + fwd * (size.x * 0.5 + 0.01), Vector3(1.0, 0.25, 0.02), _book_mat, false)
		stack.rotation.y = yaw
	if plants:
		_box(_extras, Vector3(pos.x, size.y + 0.2, pos.z), Vector3(0.3, 0.4, 0.3), _plant_mat, false)


## 창문 띠 (바깥 벽 안쪽 면). yaw = 창이 보는 방향, sill_plants = 창틀 화분
func _window(center: Vector3, width: float, yaw: float, sill_plants := false) -> void:
	if width <= 0.2:
		return
	var w := _box(_extras, center, Vector3(width, 1.3, 0.03), _window_mat, false)
	w.rotation.y = yaw
	if sill_plants:
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var n := int(width / 0.8)
		for i in n:
			var p := center + right * (-width * 0.5 + 0.4 + i * 0.8) + fwd * 0.15
			_box(_extras, Vector3(p.x, 1.05, p.z), Vector3(0.2, 0.2, 0.2), _plant_mat, false)


## 소화기 (월드 x-z): 빨간 통
func _extinguisher(p: Vector2) -> void:
	_box(_extras, Vector3(p.x, 0.27, p.y), Vector3(0.18, 0.54, 0.18), _red_mat, false)


## 옥내소화전 함 (월드 위치, 앞면 방향)
func _hydrant(pos: Vector3, yaw: float) -> void:
	var b := _box(_extras, pos, Vector3(0.75, 1.1, 0.12), _red_mat, false)
	b.rotation.y = yaw
	var l := Label3D.new()
	l.text = "소화전"
	l.font_size = 28
	l.pixel_size = 0.004
	l.double_sided = false
	_extras.add_child(l)
	l.position = pos + Vector3(sin(yaw), 0, cos(yaw)) * 0.07 + Vector3(0, 0.3, 0)
	l.rotation.y = yaw


## 대피안내도의 소화기·옥내소화전 위치와 천장 비상구 유도등
func _place_safety() -> void:
	var f := WALL_T * 0.5 + 0.12
	for p in [Vector2(41.6, -CW), Vector2(43.5, CW), Vector2(3.8, CW)]:
		var z: float = p.y * MAP_SCALE + (f if p.y < 0 else -f)
		_extinguisher(Vector2(p.x * MAP_SCALE, z))
	_extinguisher(Vector2(EAST_END * MAP_SCALE - f, 0.8))
	_hydrant(Vector3(40.25 * MAP_SCALE, 1.05, -CW * MAP_SCALE + WALL_T * 0.5 + 0.07), 0.0)
	_hydrant(Vector3(STAIR_S_X.x * MAP_SCALE - WALL_T * 0.5 - 0.07, 1.05, 2.6 * MAP_SCALE), -PI / 2)
	# 천장 유도등: 복도를 따라 서쪽(남쪽 비상계단)으로 직진. 화살표는 위(앞으로 곧장)를 가리킨다
	for x in [12.0, 24.0, 36.0, 47.0]:
		var p := Vector3(x * MAP_SCALE, WALL_H - 0.25, 0.0)
		_box(_extras, p, Vector3(0.05, 0.3, 0.9), _exit_sign_mat, false)
		var l := Label3D.new()
		l.text = "▲ 비상구"
		l.font_size = 30
		l.pixel_size = 0.005
		l.double_sided = false
		l.modulate = Color(0.85, 1.0, 0.9)
		_extras.add_child(l)
		l.position = p + Vector3(0.04, 0, 0)
		l.rotation.y = PI / 2

# ---------------------------------------------------------------- 도형 도우미

func _floor_rect_r(x0: float, x1: float, z0: float, z1: float) -> void:
	_floor_rect(x0 * MAP_SCALE, x1 * MAP_SCALE, z0 * MAP_SCALE, z1 * MAP_SCALE)
	_map_floors.append(PackedVector2Array([_w(x0, z0), _w(x1, z0), _w(x1, z1), _w(x0, z1)]))


func _floor_poly_r(points: PackedVector2Array) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(v * MAP_SCALE)
	_floor_poly(p)
	_map_floors.append(p)


## a→b 벽. gaps = [[시작, 끝], ...]: 축 정렬 벽은 그 축의 월드 좌표, 사선 벽은 a 에서의 월드 거리.
## 양 끝은 WALL_T/2 만큼 늘려 모서리 틈을 막는다. 틈 위에는 인방을 얹는다.
func _wall_seg(a: Vector2, b: Vector2, gaps: Array = []) -> void:
	var length := a.distance_to(b)
	if length < 0.001:
		return
	var dir := (b - a) / length
	var cuts: Array = []
	for g in gaps:
		var s0: float = g[0]
		var s1: float = g[1]
		if absf(dir.x) > 0.999:
			s0 = (s0 - a.x) * signf(dir.x)
			s1 = (s1 - a.x) * signf(dir.x)
		elif absf(dir.y) > 0.999:
			s0 = (s0 - a.y) * signf(dir.y)
			s1 = (s1 - a.y) * signf(dir.y)
		cuts.append([minf(s0, s1), maxf(s0, s1)])
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var pieces: Array = []
	var cur := -WALL_T * 0.5
	for c in cuts:
		if c[0] > cur:
			pieces.append([cur, c[0]])
		cur = maxf(cur, c[1])
	if length + WALL_T * 0.5 > cur:
		pieces.append([cur, length + WALL_T * 0.5])
	var rot := atan2(-dir.y, dir.x)
	for c in cuts:
		var s0: float = maxf(c[0], 0.0)
		var s1: float = minf(c[1], length)
		if s1 - s0 < 0.02:
			continue
		var lc: Vector2 = a + dir * ((s0 + s1) * 0.5)
		var lintel := _box(nav_region, Vector3(lc.x, (DOOR_H + WALL_H) * 0.5, lc.y), Vector3(s1 - s0, WALL_H - DOOR_H, WALL_T), _wall_mat)
		lintel.rotation.y = rot
	for p in pieces:
		var l: float = p[1] - p[0]
		if l < 0.02:
			continue
		var c2: Vector2 = a + dir * ((p[0] + p[1]) * 0.5)
		var body := _box(nav_region, Vector3(c2.x, WALL_H * 0.5, c2.y), Vector3(l, WALL_H, WALL_T), _wall_mat)
		body.rotation.y = rot


func _floor_rect(x0: float, x1: float, z0: float, z1: float) -> void:
	var size := Vector3(absf(x1 - x0), 0.2, absf(z1 - z0))
	var pos := Vector3((x0 + x1) * 0.5, -0.1, (z0 + z1) * 0.5)
	_box(nav_region, pos, size, _floor_mat)


## 다각형 바닥 (x-z 평면, y=0)
func _floor_poly(points: PackedVector2Array) -> void:
	var idx := Geometry2D.triangulate_polygon(points)
	if idx.is_empty():
		push_warning("floor polygon could not be triangulated")
		return
	var verts := PackedVector3Array()
	for i in idx.size() / 3:
		var p0 := points[idx[i * 3]]
		var p1 := points[idx[i * 3 + 1]]
		var p2 := points[idx[i * 3 + 2]]
		# Godot 앞면(시계 방향) 기준으로 위를 보게 맞춘다. 반대면 네비메시가 '천장'으로 보고 무시한다.
		if (p1 - p0).cross(p2 - p0) < 0.0:
			var t := p1
			p1 = p2
			p2 = t
		verts.append(Vector3(p0.x, 0, p0.y))
		verts.append(Vector3(p1.x, 0, p1.y))
		verts.append(Vector3(p2.x, 0, p2.y))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _floor_mat
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	shape.backface_collision = true
	col.shape = shape
	body.add_child(col)
	body.add_child(mi)
	nav_region.add_child(body)


## 방 문 하나. hinge = 경첩 위치(월드 x-z), dir = 닫혔을 때 문이 뻗는 방향, into = 방 안쪽 방향.
func _room_door(hinge: Vector2, dir: Vector2, width: float, into: Vector2, locked: bool, glass := false) -> void:
	var door := StaticBody3D.new()
	door.set_script(RoomDoorScript)
	door.width = width
	door.height = DOOR_H
	door.locked = locked
	door.glass = glass
	var rot := atan2(-dir.y, dir.x)
	var a := deg_to_rad(90.0)
	var swung := Vector2(cos(rot + a), -sin(rot + a))
	door.open_angle_deg = 90.0 if swung.dot(into) > 0.0 else -90.0
	door.position = Vector3(hinge.x, 0.0, hinge.y)
	door.rotation.y = rot
	doors_root.add_child(door)


func _sign(text: String, pos: Vector3, rot_y: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 36
	label.pixel_size = 0.005
	label.modulate = Color(0.75, 0.78, 0.82)
	label.outline_size = 0
	label.double_sided = false
	_extras.add_child(label)
	label.position = pos
	label.rotation.y = rot_y


func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, collide := true) -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	if not collide:
		parent.add_child(mi)
		mi.position = pos
		return mi
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.add_child(mi)
	parent.add_child(body)
	body.position = pos
	return body
