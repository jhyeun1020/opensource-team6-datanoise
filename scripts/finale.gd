extends Node
## 마지막 탈출 구간 연출 (담당 D)
## 플레이테스트 #16 피드백: "3가지 노드를 모두 정제한 후의 분위기 변화가 크지 않다"
##
## 노드 3개 정제 → 잠깐 정전 → 비상등(천천히 밝아졌다 어두워지는 빨강) + 경보음.
## 초록 비상구 쪽 조명만 밝아져서 나갈 곳이 보인다. 괴물이 빨라지는 것은 monster.gd 가 맡는다.
## 빠르게 번쩍이는 효과는 쓰지 않는다 (광과민성 배려: 2.6초에 한 번 부드럽게).
##
## 레벨 생성기가 게임 실행 중에만 붙인다. 다시 시작하면 씬과 함께 새로 만들어진다.

const BLACKOUT_TIME := 1.6
const PULSE_PERIOD := 2.6
const ALARM_DB := -22.0      # 괴물 발소리를 가리지 않을 크기
const EMERGENCY := Color(1.0, 0.1, 0.06)

var active := false
var alarm: AudioStreamPlayer

var _lights: Array[OmniLight3D] = []
var _exit_lights: Array[OmniLight3D] = []
var _t := 0.0


func _ready() -> void:
	GameManager.node_purified.connect(_on_node_purified)
	GameManager.game_won.connect(_on_game_won)


## 조명을 모은다. 초록 조명은 비상구 쪽이라 따로 둔다.
func setup(light_root: Node) -> void:
	for l in light_root.find_children("*", "OmniLight3D", true, false):
		var c: Color = l.light_color
		if c.g > c.r and c.g > c.b:
			_exit_lights.append(l)
		else:
			_lights.append(l)


func _on_node_purified(_index: int, count: int) -> void:
	if active or count < GameManager.TOTAL_NODES:
		return
	active = true
	_t = 0.0
	for l in _lights:
		l.light_color = EMERGENCY
		l.light_energy = 0.0
	for l in _exit_lights:
		l.light_energy = 2.2
		l.omni_range = 10.0
	if Sound.streams.has("alarm"):
		alarm = AudioStreamPlayer.new()
		alarm.stream = Sound.streams["alarm"]
		alarm.volume_db = ALARM_DB
		alarm.bus = "Ambient"
		add_child(alarm)
		alarm.play()


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	var e := 0.0
	if _t > BLACKOUT_TIME:
		e = 0.25 + 1.15 * (0.5 - 0.5 * cos((_t - BLACKOUT_TIME) * TAU / PULSE_PERIOD))
	for l in _lights:
		l.light_energy = e


func _on_game_won() -> void:
	if alarm:
		create_tween().tween_property(alarm, "volume_db", -60.0, 1.0)
