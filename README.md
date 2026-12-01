# 🎒 UHF-RFID 기반 외출 소지품 자동 감지 및 알림 시스템

**외출 목적과 일정에 맞는 준비물 목록을 RFID 감지 결과와 비교해, 현관에서 누락 물품을 확인하는 스마트 소지품 관리 시스템입니다.**

<sub>국립한국해양대학교 전자정보통신공학과 · 2026 캡스톤디자인</sub>

**RFID · Raspberry Pi · Firebase · Flutter**

[프로젝트 소개](#-프로젝트-소개) · [구현 화면](#-구현-화면) · [시스템 구성](#-시스템-구성) · [실행 방법](#-설치-및-실행) · [성과](#-프로젝트-성과)

## 🎯 프로젝트 소개

외출할 때 지갑이나 열쇠를 두고 나오는 불편에서 출발했습니다. 항상 챙겨야 하는 필수품과 등교·운동 등 일정에 따라 달라지는 준비물을 구분하고, 사용자가 외출 전에 누락을 확인하도록 돕습니다.

모바일 앱에서 물품과 일정을 설정하면 UHF-RFID(Ultra-High Frequency Radio Frequency Identification) 리더기가 물품에 부착된 태그를 읽고, Raspberry Pi가 필요한 물품 목록과 대조하여 LCD에 감지 여부를 표시합니다.

> 이 저장소는 전체 시스템 중 **Raspberry Pi에서 실행하는 RFID 제어·일정 판단·Firebase 연동·화면 표시 코드**를 포함합니다. 모바일 앱 소스는 현재 저장소에 포함되어 있지 않습니다.

## ✨ 주요 기능

| 기능 | 내용 |
| --- | --- |
| RFID 태그 등록 | 단일 태그의 EPC(Electronic Product Code)를 읽어 앱의 물품 등록 과정에 전달 |
| 중복 등록 안내 | 기존 인벤토리에 등록된 태그를 감지하면 중복 상태 표시 |
| 상황별 준비물 설정 | 항상 확인할 필수품, 요일·시간별 반복 일정, 날짜별 일회성 일정 구분 |
| 다중 태그 감지 | 필요한 태그 집합과 감지한 태그 집합을 비교하여 누락 물품 판별 |
| 현관 LCD 표시 | 필수품과 일정별 물품을 나누어 감지 상태·누락 개수 표시 |
| 클라우드 연동 | Firestore의 물품·일정 변경 수신 및 원격 모드 전환 |
| 로컬 캐시 | 마지막으로 동기화한 물품과 일정을 JSON 파일로 보관 |

## 🏠 설치 환경 구상

<p align="center">
  <img src="readme-entrance-concept.png" alt="현관문에 RFID 리더기와 LCD를 배치한 초기 설치 구상" width="720">
</p>

<sub>노션 팀 발표 자료의 현관 설치 구상 이미지입니다. 실제 설치 사진이 아닌 초기 배치 시각화입니다.</sub>

## 📷 구현 화면

노션 팀 개발 기록에 남긴 **모바일 앱과 LCD 구현 화면**입니다. 개발 당시 화면으로, 현재 저장소의 UI와 일부 차이가 있습니다.

<table>
<tr><th>모바일 앱 · 홈</th><th>모바일 앱 · 물품 관리</th></tr>
<tr><td align="center"><img src="readme-app-0.png" alt="모바일 앱 홈 화면" width="260"></td><td align="center"><img src="readme-app-1.png" alt="등록 물품 관리 화면" width="260"></td></tr>
</table>

| 태그 등록 | 일정별 물품 감지 |
| --- | --- |
| ![LCD 태그 등록 화면](readme-lcd-0.png) | ![LCD 물품 감지 화면](readme-lcd-7.png) |

## 🔗 시스템 구성

```mermaid
flowchart TD
    App["모바일 앱: 물품·일정 설정"] <--> DB["Firebase Firestore"]
    DB <--> Pi["Raspberry Pi: 목록 생성·누락 판단"]
    Tags["소지품의 UHF-RFID 태그"] --> Reader["FM-50X RFID 리더기"]
    Reader <-->|"Serial · 38400 baud"| Pi
    Pi --> LCD["LCD: 필수품·일정별 감지 상태"]
```

### 사용 흐름

1. 앱에서 등록 모드를 요청하면 리더기가 태그를 읽고 EPC를 Firestore에 전달합니다.
2. 앱에서 물품명과 필수품·카테고리·일정을 설정합니다.
3. Raspberry Pi가 현재 날짜·요일·시간에 해당하는 물품 목록을 구성합니다.
4. 감지 모드에서 여러 태그를 읽어 준비물 목록과 비교합니다.
5. LCD에서 챙긴 물품과 누락 물품을 확인합니다.

현재 감지 로직은 **스캔 세션 동안 읽은 태그를 누적**합니다. 한 번 감지한 물품을 리더기 범위 밖으로 옮겨도 같은 세션에서는 감지 상태가 유지되며, 새 점검을 시작하려면 스캔을 초기화해야 합니다.

## 🛠️ 기술 구성

| 구분 | 기술·장비 |
| --- | --- |
| 실행 장치 | Raspberry Pi |
| RFID | FM-50X UHF-RFID 리더기, 물품 부착용 태그 |
| 하드웨어 통신 | pySerial, ASCII 명령 프레임 |
| 임베디드 소프트웨어 | Python, threading |
| LCD 화면 | Pygame, 800 × 480 |
| 클라우드 | Firebase Admin SDK, Cloud Firestore |
| 모바일 앱 | Flutter — 팀 개발 기록 기준, 소스 별도 |
| 데이터 보관 | JSON 캐시, 날짜별 로그 |

## 📂 저장소 구조

| 경로 | 역할 |
| --- | --- |
| [`rfid_system/main.py`](rfid_system/main.py) | 초기화, 모드 전환, 모듈 연결, UI 메인 루프 |
| [`modules/rfid_protocol.py`](rfid_system/modules/rfid_protocol.py) | FM-50X 명령 프레임 생성, 응답 분리, EPC 추출 |
| [`modules/registration_manager.py`](rfid_system/modules/registration_manager.py) | 태그 등록, 중복 확인, 신규 EPC 전달 |
| [`modules/detection_manager.py`](rfid_system/modules/detection_manager.py) | 다중 태그 감지, 누적 집합 관리, 누락 비교 |
| [`modules/schedule_manager.py`](rfid_system/modules/schedule_manager.py) | 일정 캐시, 현재 필요한 물품 계산, 시간 감시 |
| [`modules/firebase_handler.py`](rfid_system/modules/firebase_handler.py) | Firestore 동기화, 모드 수신, 등록 태그 업로드 |
| [`utils/ui_renderer_v2.py`](rfid_system/utils/ui_renderer_v2.py) | 대기·등록·감지 화면 렌더링 |
| [`utils/logger.py`](rfid_system/utils/logger.py) | 콘솔·파일 로그 |
| [`rfid_system/README.md`](rfid_system/README.md) | 하위 실행 모듈 안내 |

## 🚀 설치 및 실행

### 1. 환경 준비

Python 3 환경과 디스플레이, RFID 리더기의 시리얼 연결이 필요합니다.

```bash
git clone https://github.com/taketezy/CAPSTONE_2026.git
cd CAPSTONE_2026/rfid_system

python -m venv .venv
source .venv/bin/activate
python -m pip install pygame pyserial firebase-admin
```

Windows에서는 가상환경 활성화 명령을 다음과 같이 사용합니다.

```powershell
.venv\Scripts\Activate.ps1
```

한글 물품명을 표시하려면 나눔고딕 등 한글 폰트가 필요합니다. UI는 Raspberry Pi의 `/usr/share/fonts/truetype/nanum/NanumGothic.ttf` 등을 순서대로 탐색합니다.

### 2. Firebase 설정

1. 사용할 Firebase 프로젝트에서 Cloud Firestore를 준비합니다.
2. Firebase Admin SDK 서비스 계정 JSON 키를 `rfid_system/`에 배치합니다.
3. `modules/firebase_handler.py`의 `cred_filename`을 키 파일명에 맞춥니다.
4. 같은 파일의 `databaseURL`을 사용할 프로젝트의 Realtime Database 주소에 맞춥니다. 현재 코드는 이 주소를 초기화 설정에 포함하지만, 물품·일정·모드의 실제 리스너는 **Firestore**를 사용합니다.

인증 키는 저장소에 포함되어 있지 않습니다. 현재 `.gitignore`는 코드의 기본 키 파일명을 제외하므로, 다른 이름을 사용한다면 해당 파일도 제외 목록에 추가합니다.

### 3. 리더기 연결 설정

`main.py`에서 운영체제별 기본 포트를 선택합니다. 실제 연결 포트에 맞게 `SERIAL_PORT`를 수정합니다.

| 운영체제 | 기본 포트 |
| --- | --- |
| Windows | `COM4` |
| macOS | `/dev/cu.usbserial-0001` |
| Linux / Raspberry Pi | `/dev/ttyACM0` |

통신 속도는 `38400 baud`입니다. Linux에서는 실행 계정에 해당 시리얼 장치의 접근 권한이 필요합니다.

### 4. 실행

`rfid_system/` 디렉터리에서 실행합니다.

```bash
python main.py
```

리더기나 Firebase 연결에 실패해도 UI가 열릴 수 있지만, 실제 태그 감지와 클라우드 연동에는 장비·인증 설정이 필요합니다. 가상 태그를 생성하는 시뮬레이터는 포함되어 있지 않습니다.

## 🎮 조작 방법

| 키 | 동작 |
| --- | --- |
| `R` | 등록 모드 |
| `D` | 감지 모드 |
| `I` | 대기 모드 |
| `S` | 감지 모드에서 스캔 초기화 / 다시 시작 |
| `↑` / `↓` | 대기 모드에서 RF 출력 설정값 증감 |
| `Esc` | 종료 |

Firestore의 `system_control/rpi_01.mode`를 `idle`, `registration`, `detection`으로 변경해 원격으로 전환할 수도 있습니다. 일정 감시는 약 1분 간격으로 활성 일정을 확인하여 감지 모드를 요청합니다.

현재 UI 입력은 키보드 이벤트로 구현되어 있습니다.

## ☁️ Firestore 데이터 구조

아래 경로와 필드는 현재 Python 코드가 읽고 쓰는 형식입니다.

| 경로 | 주요 필드 | 용도 |
| --- | --- | --- |
| `All/{물품명}` | `tag_id` 또는 `tagID` | 물품명과 EPC 매핑 |
| `categories/essential` | `isActive`, `tags` | 일정과 무관하게 확인할 필수품 |
| `categories/{카테고리명}` | `isActive`, `tags`, `days`, `startTime`, `endTime`, 선택적 `date` | 반복 일정별 준비물 |
| `calendar/{일정명}` | `calendarDate`, `startTime`, `endTime`, `tags` | 날짜별 일회성 준비물 |
| `system_control/rpi_01` | `mode` | 장치 모드 제어 |
| `system_control/Tag_ID` | `new` | 신규 등록을 위해 스캔한 EPC 전달 |

- `tags`는 물품명 배열을 EPC로 변환하며, EPC 문자열을 직접 입력하는 형식도 처리합니다.
- 날짜는 `YYYY-MM-DD`, 시간은 `HH:MM` 형식을 사용합니다.
- 일정 판단의 `days`는 **월요일 0 ~ 일요일 6**입니다.
- 캘린더 일정에서 시간을 생략하면 `00:00 ~ 23:59`로 처리합니다.
- 여러 일정이 겹치면 해당 일정들의 물품을 합쳐 확인합니다.

### 생성 파일

| 파일 | 내용 |
| --- | --- |
| `rfid_system/local_inventory.json` | 물품명 → EPC 매핑 |
| `rfid_system/local_schedule.json` | 카테고리·캘린더 일정 |
| `rfid_system/logs/` | 동작 로그 |

## 📌 구현 범위 및 참고사항

<details>
<summary><strong>현재 코드의 동작 특성과 추가 검증 과제 펼치기</strong></summary>


- **단일 리더기 실행 구성:** 등록·감지 모듈은 복수 시리얼 객체를 받을 수 있으나, 현재 `main.py`는 리더기 한 대를 연결합니다.
- **일정 갱신:** Firestore 변경은 캐시에 반영됩니다. 다만 현재 `main.py`는 데이터 변경 콜백을 연결하지 않아, 이미 감지 중인 화면의 준비물 목록이 즉시 재계산된다고 보장할 수 없습니다. 목록을 다시 적용하려면 대기 모드로 전환한 뒤 감지 모드에 진입합니다.
- **요일 표시:** 일정 판단은 월요일 0 기준이나, `main.py`의 요일 표시 배열은 일요일 0 기준이므로 화면의 요일 표시에 차이가 있을 수 있습니다.
- **출력 제어:** 출력 설정 명령은 프로토콜 코드에 추정값으로 표시되어 있습니다. 실제 적용 명령과 허용 범위는 사용하는 리더기 사양으로 확인해야 합니다.
- **운용 검증:** 태그 부착 위치·방향·물품 간 겹침과 설치 환경에 따른 인식 안정성, 가정에서의 장기 운용은 추가 검증 과제입니다.

</details>

## 🏆 프로젝트 성과

- **2026 국립대학육성사업 상반기 캡스톤디자인 경진대회 — 우수상**
- **대한임베디드공학회 2026 ICT 대학생 논문 경진대회 — 장려상**
- **지역성장 인재양성체계(앵커) 사업단 2026학년도 상반기 캡스톤디자인 경진대회 — 우수상**
- **특허 준비:** 관련 선행기술조사 완료 및 대학 지식재산권(IP) 심의 승인. 출원·등록 완료 단계는 아닙니다.

## 👥 팀

**이지원 · 백채희 · 조유겸 · 황태욱**

이지원은 팀장 및 프론트엔드 담당으로 사용자 시나리오·예외 정책 수립, 모바일 앱 화면 설계·개발, 기능 간 연동 조율과 시연·발표를 수행했습니다. 팀은 RFID 하드웨어, 백엔드·클라우드, 앱을 분담하여 전체 시스템을 구현했습니다.

