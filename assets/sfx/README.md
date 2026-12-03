# 사운드 (assets/sfx)

여기 있는 `.wav` 38개는 **전부 직접 합성한 소리**다. 녹음 파일이나 외부 에셋을 쓰지 않았으므로 저작권·라이선스 문제가 없다 (프로젝트 MIT 라이선스에 포함).

- 만드는 법: `python tools/make_sfx.py` (Python 3 + NumPy). 고정 시드라 몇 번을 돌려도 똑같은 파일이 나온다.
- 재생: `scripts/sound.gd` (Autoload `Sound`). 각 스크립트는 `Sound.play(...)` / `Sound.play_at(...)` 한 줄로 소리를 낸다.
- 소리를 고치려면 `tools/make_sfx.py` 의 해당 함수 숫자를 바꾸고 다시 실행 → 에디터가 자동으로 다시 불러온다.
- 크기(볼륨)는 소리를 내는 스크립트 쪽 `volume_db` 로 맞춘다.

| 파일 | 소리 | 어디서 | 담당 |
|---|---|---|---|
| step_1~4 | 내 발소리 (4종 번갈아) | player.gd `_update_footsteps` | A |
| flash_click | 손전등 딸깍 | player.gd `_set_flashlight` | A |
| monster_static (루프) | 괴물 몸의 지지직. 가까울수록 크게, 추격·빛에 굳음일 때 더 크고 높게 | monster.gd | B |
| monster_step_1~2 | 괴물의 무거운 발걸음 (위치 소리) | monster.gd `_update_footsteps` | B |
| monster_wake | 첫 정제 후 괴물이 깨어나는 소리 | monster.gd `_play_state_sound` | B |
| monster_screech | 추격 시작 글리치 비명 (4초 쿨다운) | monster.gd | B |
| monster_frozen | 손전등에 굳을 때 전기 튀는 소리 | monster.gd | B |
| heartbeat | 괴물이 가까울수록 빨라지는 심장 박동 | sound.gd `threat()` | B |
| term_boot | 터미널 기동음 | terminal.gd `interact` | C |
| terminal_hum (루프) | 정제 전 터미널 웅웅. 소리로 터미널을 찾아갈 수 있다 | terminal.gd | C |
| key_beep | 0/1 입력 삑 (0은 낮게, 1은 높게) | minigame.gd `_on_bit` | C |
| error_buzz | 오답·시간 초과 경고음 | minigame.gd | C |
| purify_done | 정제 완료 + 노이즈가 걷히는 소리 | sound.gd (node_purified) | C |
| door_open / door_close | 방 문 여닫기 | room_door.gd | D |
| door_locked | 잠긴 문 덜컹 | room_door.gd | D |
| door_slam | 괴물이 문을 쾅 밀어젖힘 | room_door.gd | D |
| door_creak | 계단실 로비 문 끼익 (게임 시작) | start_door.gd | D |
| gate_open | 비상구 개방: 강렬한 노이즈 + 육중한 소리 (기획안 6p) | door.gd | D |
| amb_hum (루프) | 건물 전기 험 + 환기구 바람 | sound.gd | D |
| amb_noise (루프) | 데이터 노이즈 층. 정제할수록 작아진다 (화면 노이즈와 같은 값) | sound.gd | D |
| alarm (루프) | 노드 3개 정제 후 비상 경보음 | finale.gd | D |
| server_hum (루프) | ML303 서버실 팬 소리 | level_builder.gd | D |
| amb_knock / amb_spark / amb_creak | 가끔 멀리서 들리는 노크·스파크·삐걱 (연출만, 괴물은 못 들음) | sound.gd | D |
| death / respawn | 사망 / 리스폰 | sound.gd | D |
| win | 탈출 | sound.gd | D |
| paper / paper_unfold | 약도 쪽지 줍기 / [M] 약도 펼치기·접기 | sound.gd, hud.gd | D |
| ui_chime | 처음 들어간 방 (방 도감 +1) | sound.gd | D |
| quiz_ok / quiz_no | 약도 퀴즈 정답 / 오답 | quiz.gd | D |

녹음된 소리로 바꾸고 싶으면 같은 이름의 `.wav` 로 덮어쓰면 된다. 이때는 출처·라이선스를 이 표와 루트 README 의 "사용한 오픈소스" 표에 반드시 적는다 (후보: freesound CC0 필터, Kenney CC0).
