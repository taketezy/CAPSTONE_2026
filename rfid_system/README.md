# RFID 기반 소지품 관리 시스템

RFID 리더기와 Firebase를 연동하여 소지품을 자동으로 등록·감지하고, Pygame 기반 터치스크린 UI로 상태를 실시간으로 표시하는 라즈베리파이 임베디드 시스템입니다.

---

## 시스템 구성

```
main.py                         # 메인 오케스트레이터
modules/
  ├── rfid_protocol.py          # RFID 리더기 프로토콜 (FM-50X, ASCII 기반)
  ├── registration_manager.py   # 태그 등록 관리
  ├── detection_manager.py      # 태그 감지 및 비교
  ├── firebase_handler.py       # Firebase RTDB / Firestore 연동
  └── schedule_manager.py       # 시간 기반 스케줄 관리
utils/
  ├── ui_renderer_v2.py         # Pygame UI 렌더링
  └── logger.py                 # 로깅 유틸리티
capstone-cb429-firebase-adminsdk-fbsvc-766ca694be.json  # Firebase 인증 키
```

---

## 동작 모드

| 모드 | 설명 |
|---|---|
| `idle` | 대기 상태. RF 출력 세기 조절 가능 |
| `registration` | RFID 태그를 스캔하여 Firebase에 신규 등록 |
| `detection` | 스케줄에 따른 필수/카테고리 물품 소지 여부 확인 |

모드 전환은 Firebase Firestore의 `system_control/rpi_01` 문서의 `mode` 필드 변경으로 원격 제어되며, 시간 기반 스케줄에 의해 자동 전환됩니다.

---

## Firebase 구조

| 컬렉션 | 설명 |
|---|---|
| `All` | 전체 물품 인벤토리 (물품명 → 태그 EPC 매핑) |
| `categories` | 요일·시간 기반 반복 스케줄 및 물품 목록 |
| `calendar` | 날짜 기반 일회성 이벤트 스케줄 |
| `system_control` | 모드 제어 및 신규 태그 등록 신호 |

---

## 설치

### 필수 패키지

```bash
pip install pygame pyserial firebase-admin
```

### Firebase 인증 키

프로젝트 루트에 Firebase Admin SDK JSON 키 파일이 있어야 합니다.  
(`capstone-cb429-firebase-adminsdk-fbsvc-766ca694be.json`)

---

## 실행

```bash
python main.py
```

### 시리얼 포트 설정

`main.py` 상단의 `SERIAL_PORT` 값이 OS에 따라 자동으로 설정됩니다.

| OS | 기본값 |
|---|---|
| Windows | `COM4` |
| macOS | `/dev/cu.usbserial-0001` |
| Linux / RPi | `/dev/ttyACM0` |

포트가 다를 경우 `main.py`의 해당 값을 직접 수정하세요.

---

## 키보드 단축키 (실행 중)

| 키 | 동작 |
|---|---|
| `R` | 등록 모드 전환 |
| `D` | 감지 모드 전환 |
| `I` | 대기 모드 전환 |
| `S` | 감지 모드에서 수동 스캔 시작 / 초기화 |
| `↑` / `↓` | 대기 모드에서 RF 출력 세기 조절 (±2 dBm) |
| `ESC` | 프로그램 종료 |

---

## 로컬 캐시 파일

Firebase 연결 없이도 마지막 동기화 데이터를 사용할 수 있도록 로컬에 캐시됩니다.

| 파일 | 내용 |
|---|---|
| `local_inventory.json` | 물품명 → 태그 EPC 매핑 |
| `local_schedule.json` | 카테고리 및 캘린더 스케줄 |
| `logs/rfid_YYYYMMDD.log` | 날짜별 동작 로그 |

---

## 하드웨어 요구사항

- RFID 리더기: FM-50X (ASCII 프로토콜, 38400 baud)
- 디스플레이: 800×480 해상도 (터치스크린 권장)
- 플랫폼: 라즈베리파이 (Linux), macOS, Windows 모두 실행 가능
