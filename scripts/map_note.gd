extends StaticBody3D
## 3층 약도 쪽지 (학습 기능)
## 북쪽 계단실 로비 문 옆 받침대 위에 놓여 있다. E로 주우면 [M] 키로 3층 약도를 볼 수 있다.
## 메시와 충돌은 레벨 생성기(_place_map_note)가 붙인다.

var prompt_text := "[E]  3층 약도 쪽지 줍기"


func _ready() -> void:
	add_to_group("map_note")


func can_interact() -> bool:
	return not GameManager.has_map


func interact(_player: Node) -> void:
	if GameManager.has_map:
		return
	GameManager.pick_map()
	GameManager.emit_noise(global_position, 0.1)  # 종이 바스락
	queue_free()
