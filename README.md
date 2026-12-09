# 미디어랩스: 데이터 노이즈 — 초단기 공포 탈출 게임

![비상등이 켜진 미디어랩스관 3층 복도 (게임 화면)](docs/screenshots/finale_after.png)

**신입생이 학과 건물을 몸으로 익히게 하는 공포 탈출 게임.** 미디어랩스관 3층(AI·빅데이터학과 구역)을 실제 대피안내도와 현장 영상대로 만든 맵에서, 괴물을 피해 서버 노드 3개를 정제하고 비상계단으로 탈출한다. 탈출하면 약도 퀴즈로 방 위치를 확인한다.

오픈소스SW 6조 팀 프로젝트 · Godot 4 · MIT 라이선스 · 공개 빌드 **v0.3** (2026-12-03, [Releases](https://github.com/jhyeun1020/opensource-team6-datanoise/releases))

**목차** — [바로 플레이하기](#바로-플레이하기-windows) · [게임 소개](#게임-소개) · [조작](#조작) · [소스에서 실행](#소스에서-실행-godot) · [폴더 구성](#폴더-구성) · [협업 방식](#협업-방식) · [사용한 오픈소스](#사용한-오픈소스)

## 바로 플레이하기 (Windows)

Godot을 설치하지 않아도 된다.

1. [Releases](https://github.com/jhyeun1020/opensource-team6-datanoise/releases/latest)에서 `DataNoise_v0.3_windows.zip` 을 받는다.
2. zip을 마우스 오른쪽 → **압축 풀기**로 폴더째 푼다. (zip 안에서 바로 실행하면 안 될 수 있다.)
3. `DataNoise.exe` 를 실행한다. "Windows의 PC 보호" 창이 뜨면 **추가 정보 → 실행**. (서명하지 않은 학생 프로젝트라서 뜨는 경고다.)
4. 화면이 검거나 바로 꺼지면 같은 폴더의 `그래픽 문제 시 실행.bat` 을 실행한다. (오래된 그래픽 카드용 호환 모드)

- Windows 10/11 64비트. Mac 실행 파일은 아직 없다 (아래 [소스에서 실행](#소스에서-실행-godot)으로는 가능).
- **이어폰을 끼고** 하는 것을 권한다. 괴물 발소리와 위치가 소리로 들린다.
- 화면 노이즈·깜빡임과 깜짝 놀라는 장면이 있다.
- 자세한 설명: [`docs/플레이_설명서.txt`](docs/플레이_설명서.txt)

## 게임 소개

| | |
|---|---|
| 목표 | 오염된 서버 노드 3개를 아무 순서로 정제하고, 남쪽 비상계단(비상구)으로 탈출한다 |
| 정제 | 터미널에서 0/1 순서 입력 미니게임. 틀리면 큰 소리가 나서 괴물을 부른다 |
| 괴물 | '글리치 교수'. 첫 정제 뒤 깨어나 소리를 따라온다. 손전등으로 비추면 굳지만 배터리가 닳는다 |
| 마지막 구간 | 3개를 다 정제하면 정전, 붉은 비상등과 경보음. 괴물이 더 빠르고 귀가 밝아진다 |
| 학습 기능 | 3층 약도 쪽지(M), 방 안내·방 도감, 교수 연구실 문패, 탈출 후 약도 퀴즈 3문제 |
| 실제 맵 | 방 16개와 로비·홀·계단실·화장실을 실제 평면 비율대로. 소화기·유도등 위치까지 현장 영상대로 |

| 3층 로비 | 손전등에 굳은 괴물 | 탈출 후 약도 퀴즈 |
|---|---|---|
| ![로비](docs/screenshots/floor3_lobby.png) | ![괴물](docs/screenshots/monster_frozen.png) | ![퀴즈](docs/screenshots/learn_quiz.png) |

## 소스에서 실행 (Godot)

1. [Godot 4.3 이상](https://godotengine.org/download) 다운로드 (설치 불필요, 실행 파일 하나).
   Windows라면 터미널에서 `winget install --id GodotEngine.GodotEngine` 으로도 받을 수 있다.
2. 이 저장소를 받는다: `git clone https://github.com/jhyeun1020/opensource-team6-datanoise.git` (또는 **Code → Download ZIP**)
3. Godot 실행 → **Import** → 받은 폴더의 `project.godot` 선택 → **Edit**.
4. 에디터에서 **F5** (Run Project).
   - 그래픽이 깨지거나 느리면 에디터 상단 우측 **Forward+ → Compatibility** 로 바꾼다.
   - 한글이 네모로 보이면 Project Settings → GUI → Theme → Custom Font 에 Noto Sans KR 같은 한글 폰트를 넣는다.

Godot 4.7.2 에서 import·실행·스모크 테스트 통과 확인됨 (2026-11-24, 3층 평면 맵).

## Windows 실행 파일(exe) 만들기

내보내기 템플릿(Godot 에디터 → 편집기 → 내보내기 템플릿 관리)이 설치되어 있어야 한다. 설정은 `export_presets.cfg` 의 `Windows Desktop`.

```powershell
godot --headless --path . --export-release "Windows Desktop" export/DataNoise/DataNoise.exe
```

팀원 배포용 zip에는 `DataNoise.exe`, `docs/플레이_설명서.txt`, `docs/그래픽 문제 시 실행.bat` 을 함께 넣는다. `export/` 폴더는 Git에 올리지 않는다.

## 자동 스모크 테스트

손으로 플레이하지 않고 전체 루프를 검사한다. 파트를 고친 뒤 합치기 전에 돌려 볼 것.

```
godot --path . res://scenes/smoke_test.tscn
```

창이 잠깐 떴다가 닫히고 콘솔에 항목별 `[OK]` / `[FAIL]` 이 찍힌다. 종료 코드 0이면 통과.
검사 항목: 계단실 시작 → 로비 문 열기 → 약도 쪽지·[M] 약도 → 방 문 여닫기·잠긴 문·괴물이 문 밀어 열기 → 터미널 3개 정제(오답 처리 포함) → 문 3개 순서대로 개방 → 괴물 활성화 → 괴물이 좁은 문을 지나 모든 구역으로 길찾기 가능 → 손전등 비추면 FROZEN → 끄면 CHASE로 이동 → 접촉 사망 → 체크포인트 리스폰 → 탈출 승리 → 방 도감 기록 → 약도 퀴즈 3문제·결과 화면 대피 안내.
(에디터에서는 `scenes/smoke_test.tscn` 을 열고 **F6** 으로 현재 씬 실행.)

## 조작

| 키 | 동작 |
|---|---|
| W A S D / 방향키 | 이동 |
| Shift | 달리기 (발소리 소음 증가) |
| 마우스 | 시선 (눈높이 1.2m, 몸 반지름 0.3m) |
| F | 손전등 켜기/끄기 (배터리 소모·회복) |
| E | 문 열기·닫기 / 터미널 정제 시작 |
| 0 / 1 | 미니게임 입력 |
| ESC | 미니게임 중단 / 마우스 해제 |
| M / Tab | 3층 약도 열기·닫기 (계단실 쪽지를 주운 뒤) |
| R | 탈출 후 다시 시작 |

## 게임 흐름 (기획안 6p를 미디어랩스관 3층 실제 구조에 맞춤)

```
북쪽 계단실에서 시작 ─ E로 로비 문 열기 ─▶ 3층 로비 (AI·빅데이터학과)
  서버 노드 3개를 아무 순서로 정제한다
    ML303 서버실 / ML314 강의실(칠판 앞) / ML315 학회실
  첫 정제 후 글리치 괴물이 깨어난다
  3개 모두 정제 ─▶ 홀 옆 남쪽 비상계단 문(비상구) 열림 ─▶ 대피 동선대로 탈출
  마지막 구간: 정전 → 붉은 비상등과 경보음, 괴물이 더 빨라지고 귀가 밝아진다 (빛에 굳는 약점은 그대로)
  (엘리베이터는 대피안내도 규칙대로 '화재 시 사용 금지')
```

## 플레이테스트 반영 (이슈 #16)

| 피드백 | 바꾼 것 |
|---|---|
| 길을 찾기 어렵다, 시작할 때 노드 위치 약도가 있으면 좋겠다 | 계단실의 3층 약도 쪽지와 **M** 약도 |
| 괴물의 약점·특징이 적힌 쪽지 | 약도 쪽지 뒷면 메모 (주울 때와 약도 화면 아래에 표시) |
| 노드 3개 정제 후 괴물과 분위기 변화가 적다 | 비상등·경보음 연출(`finale.gd`), 괴물 강화(추격 4.2 → 5.0, 청취 30 → 42m) |

| 정제 전 복도 | 3개 정제 후 | 사망 연출 |
|---|---|---|
| ![](docs/screenshots/finale_before.png) | ![](docs/screenshots/finale_after.png) | ![](docs/screenshots/death_scare.png) |

## 학습 기능 (기획 목적: 신입생이 학과 건물을 익히게 한다)

| 기능 | 내용 |
|---|---|
| 3층 약도 쪽지 | 시작 계단실 로비 문 옆 받침대. E로 주우면 **M** 키로 실제 평면(대피안내도 기준) 약도를 펼친다. 현재 위치, 서버 노드, 비상구, 다른 학과 구역 표시 |
| 방 안내 · 방 도감 | 방에 들어가면 "ML304 · PC실 — 컴퓨터 실습 수업이 열리는 강의실" 같은 안내가 뜨고, 들어가 본 방이 방 도감(왼쪽 위 n / 19)과 약도에 파랗게 쌓인다 |
| 교수 연구실 문패 | 실제 문패처럼 교수님 성함 표시 (ML308 조정기, ML309 김재윤, ML310 우지영, ML312 김진형, ML311 공석) |
| 엔딩 약도 퀴즈 | 탈출하면 약도 위에서 "서버실은 어디였을까요?" 같은 3문제를 클릭으로 맞힌다 (문제는 매번 무작위) |
| 대피 안내 | 탈출은 엘리베이터가 아니라 비상계단. 결과 화면에 "불이 나면 엘리베이터 대신 비상계단으로" 안내 |

| 약도 | 퀴즈 |
|---|---|
| ![](docs/screenshots/learn_map.png) | ![](docs/screenshots/learn_quiz.png) |

학과 구역(ML301~ML316)만 플레이 공간이다. 사선 복도에서 ML316을 지나면 "다른 학과 구역" 표지와 잔해로 막혀 있다.

## 사운드 (공포 분위기 + 플레이 단서)

효과음·환경음 38개를 `tools/make_sfx.py`(Python + NumPy)로 **직접 합성**했다. 녹음 파일·외부 에셋이 없어 라이선스 문제가 없다. 전체 목록은 [`assets/sfx/README.md`](assets/sfx/README.md).

| 소리 | 플레이에서 하는 일 |
|---|---|
| 괴물 몸의 지지직 · 무거운 발소리 (3D 위치 소리) | 보이지 않아도 괴물이 어느 쪽에서 오는지 들린다. 추격 중이면 더 크다 |
| 심장 박동 | 괴물이 가까울수록, 추격 중일수록 빠르고 크게 |
| 추격 비명 / 빛에 굳는 전기음 / 첫 등장음 | 괴물 상태가 바뀌었음을 소리로 알려 준다 |
| 터미널 웅웅 · 서버실 팬 | 정제 전 터미널과 ML303 서버실을 소리로 찾아갈 수 있다 |
| 데이터 노이즈 환경음 | 노드를 정제할수록 작아진다 (화면 노이즈와 같은 값) |
| 문 여닫기 · 잠긴 문 덜컹 · 괴물이 문 쾅 | 문 소리는 괴물도 듣는다 (소음 규칙과 같음) |
| 비상구 개방음 | 기획안 6p "강렬한 노이즈와 함께" 탈출문이 열림 |

재생은 자동로드 `Sound`(`scripts/sound.gd`) 한 곳에서 한다. 버스: `SFX`(복도 울림 리버브) / `Ambient` / `UI`, Master 에 리미터.

## 기획안 미정 항목에 대해 뼈대가 임시로 정한 규칙

기획안 9p의 세 질문에 대한 **제안**이다. 플레이테스트 후 숫자와 규칙을 바꿔도 된다. 모두 `@export` 변수라 에디터 Inspector에서 바로 조정 가능.

| 질문 | 뼈대의 규칙 | 어디서 바꾸나 |
|---|---|---|
| 실패·재시도 | 괴물 접촉 = 즉사(괴물 얼굴이 0.8초 보임). 2.4초 뒤 **마지막으로 정제한 지점**에서 재시작. 정제한 노드는 유지. 괴물은 스폰 위치로 돌아감 | `game_manager.gd` RESPAWN_DELAY, `purify_node()` |
| 괴물 접촉 결과 | 체력·자원·탄약 없음. 1회 접촉 즉사 | `monster.gd` kill_distance |
| 손전등 제약 | 켜두면 25초 분량 배터리 소모, 끄면 초당 0.6 회복. **터미널 조작 중엔 손전등을 켤 수 없음** | `player.gd` battery_* |
| 미니게임 오답 | 오답 = 큰 소음(1.0) + 처음부터 다시. 즉사는 아님. 20초 초과 = 실패 + 큰 소음. 터미널은 남아서 재시도 가능 | `minigame.gd` time_limit, mistake_noise |

## 팀 분담과 파일

| 담당 | 역할 | 파일 |
|---|---|---|
| **A 플레이어** | 이동, 손전등 배터리, 상호작용, 발소리 | `scripts/player.gd`, `scenes/player.tscn` |
| **B 괴물 AI** | 상태기계, 소음 청취, 빛 반응, 길찾기, 괴물 모습 | `scripts/monster.gd`, `scripts/monster_model.gd`, `scenes/monster.tscn` |
| **C 미니게임·UI** | 0/1 순서 입력, 패턴 대조, HUD | `scripts/minigame.gd`, `scripts/terminal.gd`, `scripts/hud.gd` |
| **D 레벨·연출** | 3층 레벨, 문, 조명, 마지막 구간 연출, 노이즈 셰이더, 사운드 | `scripts/level_builder.gd`, `scripts/door.gd`, `scripts/start_door.gd`, `scripts/room_door.gd`, `scripts/noise_overlay.gd`, `scripts/finale.gd`, `scripts/sound.gd`, `tools/make_sfx.py`, `shaders/` |

**서로의 파일을 직접 고치지 않는다.** 파트 간 접점은 아래 이벤트만 쓴다.

## 이벤트 규약 (`scripts/game_manager.gd`, 자동로드 `GameManager`)

| 시그널 | 인자 | 누가 쏘나 | 누가 받나 |
|---|---|---|---|
| `noise_emitted` | position: Vector3, loudness: 0.0~1.0 | A(발소리 0.2 / 달리기 0.45), C(터미널 기동 0.6, 키 0.3, 오답 1.0) | B(접근 판단), D(화면 노이즈 튐) |
| `node_purified` | node_index, purified_count | C(터미널) | D(문 개방, 노이즈 감소), B(활성화), HUD |
| `minigame_started` / `minigame_finished` | terminal, (success) | C | A(입력 잠금/해제) |
| `player_died` / `player_respawned` | (checkpoint) | B → GameManager | A, B, C, HUD |
| `game_won` | — | D(탈출 트리거) | 전체 (HUD는 약도 퀴즈 시작) |
| `map_picked` | — | D(약도 쪽지) | HUD |
| `room_entered` | room_id, title, desc, first_time | D(방 감지 영역) | HUD(방 안내·방 도감) |

호출 함수: `GameManager.emit_noise(pos, loudness)`, `GameManager.start_minigame(terminal)`, `GameManager.finish_minigame(terminal, ok)`, `GameManager.purify_node(i)`, `GameManager.kill_player()`, `GameManager.win()`.

괴물의 빛 판정은 `player.is_lighting(world_pos)` 한 함수만 쓴다 (켜짐 + 사거리 + 원뿔 각도 + 벽 가림 체크).

## 괴물 상태기계 (`monster.gd`)

```
DORMANT ──노드1 정제──▶ IDLE ──소음 들림──▶ INVESTIGATE ──플레이어 발견/큰 소음──▶ CHASE
   ▲                      ▲                      │                                  │
   └──(리스폰 시 노드 0개)─┘◀───도착, 못 찾음─────┴──────────4초간 놓침──────────────┘
                                   어느 상태든 손전등에 비춰지면 ▶ FROZEN ──빛 꺼짐──▶ CHASE (빠르게)
```
오른쪽 위 HUD에 현재 상태가 글자로 뜬다(디버그).

**모습: 글리치 교수** (`monster_model.gd`, `shaders/glitch_face.gdshader`). 정장 차림의 마른 사람 실루엣으로, 팔이 지나치게 길고 고개가 꺾여 있다. 얼굴 자리는 깨진 화면 노이즈다. 특정 인물을 본뜨지 않은 원본 디자인이고, 기본 도형만으로 코드에서 만든다(외부 에셋 없음).
얼굴 노이즈 색이 상태를 나타낸다: 보라 IDLE, 주황 INVESTIGATE, 빨강 CHASE(팔을 앞으로 뻗음), 하늘색 FROZEN(그 자세로 굳고 더 심하게 찢어짐).

![글리치 교수](docs/screenshots/monster_glitch_professor.png)

## 레벨 (`level_builder.gd`)

코드가 상자를 쌓아 만든다. 네비메시도 실행 시 베이크된다.
스크립트가 `@tool` 이라 **에디터에서 `scenes/main.tscn` 을 열면 맵이 3D 뷰에 그대로 보인다.** 위에서 내려다보려면 3D 뷰에서 키패드 **7**, 마우스 휠로 줌, 휠 클릭 드래그로 이동.

**평면**은 3층 복도에 붙은 '비상시 대피안내도'를 그대로 옮겼다. 축척은 안내도 1px = 0.0268m로, Polycam 스캔 실측(복도 폭 2.4m, PC실 14.6 x 7.5m)과 맞는다.
**방 종류**는 현장 영상(1분 53초, ffmpeg로 1초마다 장면 113장 추출)의 문패와 내부 모습으로 확인했다.
코드의 좌표는 모두 실제 미터이고, 만들 때 `MAP_SCALE`(기본 1.6) 배 키운다. 비율은 실제와 같고 복도는 약 3.8m가 된다.

![위에서 본 3층](docs/screenshots/floor3_top.png)

| 위치 | 방 (실제 용도) |
|---|---|
| 북쪽 줄 (서→동) | 남·여 화장실, ML301·ML302 AI·빅데이터 LAB실, **로비**(서쪽 벽 북쪽 엘리베이터(문은 남쪽)·게시판·책장, 북쪽 창가 VR 체험 코너(ㄱ자 펜스, 엘리베이터 쪽 입구), 펜스와 계단실 문 사이 의자들, 동쪽 벽 화이트보드), ML303 **서버실**(복도 쪽 유리벽, 노드 1) + 북쪽 계단실(시작), ML304 PC실, ML305 LAB실, ML306 회의실 |
| 남쪽 줄 (서→동) | EPS·TPS 창고(청소도구, 문은 복도 쪽), 남쪽 엘리베이터(화재 시 사용 금지), **비상계단(탈출 비상구)**, ML314 강의실(노드 2), ML313 강의실, ML312~ML308 교수연구실, ML307 LAB실 |
| 서쪽 | 기둥이 있는 홀, ML315 **학회실**(노드 3), ML316 LAB실, 사선 복도(ML316 이후 다른 학과 구역 → 막힘) |

- 교수연구실 문패에는 실제 교수님 성함을 넣지 않고 '교수연구실'로만 표시한다 (ML311은 공실).
- 강의실·PC실 칠판은 학회실 쪽(서쪽) 벽에 있고, 책상은 칠판을 본다.
- EPS·TPS 창고는 문이 좁아 괴물이 들어오지 못한다(숨는 곳).
- 대피안내도의 소화기·옥내소화전 위치, 복도 천장의 비상구 유도등, 홀 창가의 기둥·정수기·붙박이 책장·화분까지 현장 영상대로 넣었다.

**방 문** (`room_door.gd`): 모든 방에 문이 있고 E로 여닫는다(소음 0.25). 잠긴 문(다른 학과 ML328)은 E를 누르면 덜컹거린다(소음 0.35). 비상구는 노드 3개를 정제하면 열린다.
괴물은 닫힌 문 앞에 오면 문을 거칠게 밀어 연다(소음 0.8). 문은 플레이어와 빛·시야는 막지만 괴물 몸은 막지 않는다(충돌 레이어 3).

**방 안 가구** (방 종류 `kind`):

| 종류 | 배치 |
|---|---|
| 강의실·PC실 | 서쪽 벽 칠판, 칠판을 보는 책상 줄 (PC실은 모니터) |
| 교수연구실 | 문 열면 바로 보이는 접객 탁자, 방 가운데 책장(안쪽 교수 데스크를 가림), 안쪽 교수 데스크·모니터 |
| LAB실 | 양쪽 벽에 책상 3개씩, 책상마다 모니터·키보드·본체 |
| 회의실 | 긴 탁자와 의자 6개 |
| 서버실 | 서버 랙, 안쪽 벽 가운데 노드 터미널 |
| 화장실 | 칸막이, 세면대 |

맵을 만든 근거 자료: `reference/measurements/` (스캔 실측값, 예전 손그림). 현장 영상과 대피안내도 사진은 용량과 공개 저장소 문제로 Git에 올리지 않는다.
실제 스캔은 Godot 에디터에서 `reference/scan_viewer.tscn` 으로 볼 수 있다 (GLB는 팀 단톡방에서 받아 `reference/scans/` 에).

## 폴더 구성

| 폴더 | 내용 |
|---|---|
| `scenes/` | 씬 6개 (`main.tscn` 실행 시작점, 플레이어, 괴물, 문, 터미널, 스모크 테스트) |
| `scripts/` | GDScript 18개 (역할은 아래 [팀 분담과 파일](#팀-분담과-파일)) |
| `shaders/` | 화면 노이즈, 괴물 얼굴 글리치 셰이더 |
| `assets/sfx/` | 직접 합성한 효과음·환경음 (`tools/make_sfx.py` 로 다시 만들 수 있음) |
| `tools/` | 효과음 합성 스크립트 (Python · NumPy) |
| `docs/` | 플레이 설명서, 기획안, 스크린샷 |
| `reference/` | 맵 제작에 쓴 현장 치수·설계도·스캔 자료 |
| `.github/` | 이슈 템플릿 3종(버그, 플레이테스트, 할 일), PR 템플릿 |

## 협업 방식

`main` 은 보호 브랜치라 직접 푸시할 수 없다. 모든 변경은 **이슈 → 브랜치 → PR → main** 순서로 합친다. 브랜치 이름과 커밋 규칙은 [`CONTRIBUTING.md`](CONTRIBUTING.md).

- 할 일과 플레이테스트 의견은 [Issues](https://github.com/jhyeun1020/opensource-team6-datanoise/issues)에 템플릿으로 남긴다.
- 예: 플레이테스트 이슈 #16의 의견 → PR #21에서 반영 → v0.3 ([플레이테스트 반영](#플레이테스트-반영-이슈-16))
- 빌드는 [Releases](https://github.com/jhyeun1020/opensource-team6-datanoise/releases)에 올린다.

## 일정

**발표·시연: 2026-12-10.** 할 일은 전부 [GitHub Issues](https://github.com/jhyeun1020/opensource-team6-datanoise/issues)에 있다. 각자 하나씩 Assignee로 잡고 PR로 올린다 (방법은 `CONTRIBUTING.md`).

## 범위 규칙

괴물 1종, 미니게임 2종, 엔딩 1개. 이 셋을 넘기지 않는다.

## 사용한 오픈소스

| 이름 | 용도 | 라이선스 | 링크 |
|---|---|---|---|
| Godot Engine 4.7 | 게임 엔진 (렌더링, 물리, 네비게이션, UI, 셰이더) | MIT | https://godotengine.org |
| GDScript | 게임 로직 스크립트 언어 (Godot 내장) | MIT | https://docs.godotengine.org |
| FFmpeg | 현장 영상에서 장면 추출 (맵 제작 자료 분석) | LGPL/GPL | https://ffmpeg.org |
| Python · NumPy | 효과음 38개 합성 (`tools/make_sfx.py`: FFT 필터, 비트크러시 등) | PSF / BSD-3-Clause | https://numpy.org |

에셋을 추가하면 여기에 이름·출처·라이선스를 반드시 적는다. 후보: Kenney (CC0, kenney.nl), freesound (CC0 필터), Poly Haven (CC0).

## 라이선스

이 프로젝트의 코드는 MIT 라이선스로 공개한다. 기획안·레퍼런스 사진 등 `docs/`, `reference/` 의 자료는 팀 내부용이다.
