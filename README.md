# Cockpit 540

가민 Edge 540 용 전체 화면 데이터필드. 화면 크기가 같은 Edge 530, 830, 840 용 설치 파일도 함께 제공합니다.

이어서 작업할 때는 `NOTES.md` 를 먼저 봅니다.

## 설치

- **[Edge 540 용 내려받기 (Cockpit540.prg)](https://github.com/Evanimiya/Garmin_Datafield_YC/raw/main/download/Cockpit540.prg)** (v1.0.2)
- **[Edge 840 용 내려받기 (Cockpit840.prg)](https://github.com/Evanimiya/Garmin_Datafield_YC/raw/main/download/Cockpit840.prg)** (v1.0.2)
- **[Edge 530 용 내려받기 (Cockpit530.prg)](https://github.com/Evanimiya/Garmin_Datafield_YC/raw/main/download/Cockpit530.prg)** (v1.0.2)
- **[Edge 830 용 내려받기 (Cockpit830.prg)](https://github.com/Evanimiya/Garmin_Datafield_YC/raw/main/download/Cockpit830.prg)** (v1.0.2)

> **Edge 840 사용자께:** 840 은 테스트해 보지 않았지만 540 과 동일합니다. 이슈가 있는 경우 [Issues](https://github.com/Evanimiya/Garmin_Datafield_YC/issues) 에 알려주세요.

> **Edge 530, 830 사용자께:** 실기기에서 테스트해 보지 않았고 시뮬레이터에서만 확인했습니다. 화면은 540 과 같지만 아래 두 가지가 다릅니다. 이슈가 있는 경우 기종과 펌웨어 버전, 가능하면 화면 사진을 [Issues](https://github.com/Evanimiya/Garmin_Datafield_YC/issues) 에 알려주세요.
>
> - **FTP:** 가민 프로필 값을 읽을 수 없어 직접 입력해야 합니다. 데이터필드 설정 메뉴의 "FTP" 에서 맞춥니다 (기본 250 W).
> - **낮/밤 화면:** 기기의 데이터필드 배경색을 따라 바뀌도록 했습니다. 자동으로 바뀌지 않으면 설정 메뉴의 "화면 색" 에서 고릅니다.

1. 위 링크에서 자기 기기에 맞는 파일을 내려받습니다.
2. 기기를 USB 로 컴퓨터에 연결합니다. 맥에서는 OpenMTP 같은 MTP 전송 앱이 필요합니다.
3. 파일을 기기의 `GARMIN/APPS` 폴더에 복사합니다.
4. 케이블을 뽑고 기기를 재부팅합니다.
5. 기기에서: 활동 프로파일 > 데이터 화면 > 새로 추가 > **1필드** 레이아웃 > Connect IQ > Cockpit 540 (다른 기종에서도 이 이름으로 나옵니다)

- Edge 530, 540, 830, 840 용입니다. 다른 기종은 지원하지 않습니다.
- 개인이 만든 비공식 앱이며 Garmin 과 관계가 없습니다.
- FTP 와 심박존은 각자의 가민 프로필 값을 씁니다. 530 과 830 의 FTP 는 설정 메뉴에서 넣은 값입니다.
- 업힐 번호, 다음 업힐, 잔여 상승은 자기 코스 GPX 로 직접 빌드해야 나옵니다 (아래 "직접 빌드하기").
- 자동 업데이트가 없습니다. 새 버전이 나오면 파일을 다시 복사합니다.

## 화면

| 코스 있을 때 (낮) | 코스 없을 때 (낮) | 코스 없을 때 (밤) |
|:---:|:---:|:---:|
| <img src="docs/course-day.png" width="246" alt="코스 주행 화면, 흰 배경"> | <img src="docs/free-day.png" width="246" alt="자유 주행 화면, 흰 배경"> | <img src="docs/free-night.png" width="246" alt="자유 주행 화면, 검은 배경"> |

실기기 사진이 아니라 현재 코드의 배치와 색, 540 에 들어가는 글꼴로 그린 목업이고 값은 예시입니다.
배경은 540 의 낮/밤 설정에 따라 자동으로 바뀝니다. 바리아를 연결하면 오른쪽 위에 가민 레이더 아이콘이 겹쳐 나옵니다.

## 직접 빌드하기

코드를 고치거나 자기 코스의 업힐을 넣을 때만 필요합니다. 아래 1~5 를 따릅니다.

## 1. 맥북 준비 (처음 한 번)

1. Java 설치: https://adoptium.net
2. Garmin Connect IQ SDK Manager 설치 후 로그인: https://developer.garmin.com/connect-iq/sdk/
3. SDK Manager 에서 최신 SDK 와 기기 **Edge 540**, **Edge 840** 을 내려받기 (한 기종만 빌드하면 그 기종만). 530, 830 용도 만들려면 API level 3.3 묶음에서 **Edge 530**, **Edge 830** 도 받기
4. 터미널에서 `pip3 install pillow fonttools` (코스 변환에 필요)

## 2. 시뮬레이터로 보기

    cd Cockpit540
    ./build.sh sim        # 540
    ./build.sh sim 840    # 840 (530, 830 도 같은 방식)

서명용 키는 `key` 폴더에 있습니다. 이 키는 공유하지 마세요.
시뮬레이터 메뉴의 Simulation > Activity Data 에서 가상 데이터나 FIT 파일을 재생할 수 있습니다.

## 3. 기기에 설치

    ./build.sh        # 540, 840 용. 530, 830 은 기기 파일이 있으면 함께
    ./build.sh 540    # 540 용만
    ./build.sh 840    # 840 용만 (530, 830 도 같은 방식)

| 기기 | 설치 파일 |
|---|---|
| Edge 540 | `bin/Cockpit540.prg` |
| Edge 840 (실기기 미확인) | `bin/Cockpit840.prg` |
| Edge 530 (실기기 미확인) | `bin/Cockpit530.prg` |
| Edge 830 (실기기 미확인) | `bin/Cockpit830.prg` |

기기에 맞는 파일을 USB 로 연결한 기기의 `GARMIN/APPS` 폴더에 복사하고 분리합니다. 다른 기종에서도 앱 이름은 "Cockpit 540" 으로 나옵니다.
맥에서 540 이 보이지 않으면 OpenMTP 같은 MTP 전송 앱을 씁니다.

540 에서: 활동 프로파일 > 데이터 화면 > 새로 추가 > **1필드** 레이아웃 > Connect IQ > Cockpit 540

## 4. 코스 업힐 넣기

1. 540 에 넣은 것과 **같은 코스**의 GPX 를 `courses` 폴더에 넣습니다. 여러 개도 됩니다.
2. `python3 tools/course_tool.py`
3. `courses/코스이름.csv` 의 name 칸에서 고개 이름을 고칩니다 (5글자까지 표시). 고쳤으면 2번을 다시 실행합니다.
4. `./build.sh` 후 540 에 다시 복사합니다.

달리는 코스는 남은 거리와 현재 위치로 자동으로 고릅니다. 변환하지 않은 코스에서도
거리, ETA, 다음 기점은 나오고 업힐 번호, 다음 업힐, 잔여 상승만 `--` 로 표시됩니다.

## 5. 하단 박스 바꾸기

540 에서 데이터필드의 설정 메뉴를 열면 "코스 있을 때"와 "코스 없을 때"를 따로 바꿀 수 있습니다.
칸 번호는 줄-칸 순서입니다 (2-3 은 둘째 줄 셋째 칸).

## 화면 읽는 법

| 표시 | 뜻 |
|---|---|
| G / V | Edge / 바리아 배터리. V 는 전압이나 상태 등급으로 계산한 추정값 |
| 막대 | 위 숫자는 누적 시간(분) |
| 풍향 원 | 위쪽이 진행 방향, 빨간 점이 북쪽, 화살표는 바람이 가는 쪽. 주황 맞바람, 회색 옆바람, 초록 뒷바람 |
| 흐린 숫자 | 코스를 벗어나 마지막 값을 보여주는 중 |

FTP 와 심박존은 가민 사용자 프로필 값을 씁니다. FTP 가 없으면 250 W 로 계산합니다. 530 과 830 은 설정 메뉴의 "FTP" 값(기본 250 W)을 씁니다.

## 코스 없을 때 마지막 줄

최근 5분 파워(5분 뒤부터), 20분 최고 파워(20분 뒤부터), 해발고도, 일몰까지 남은 시간.
해가 진 뒤에는 "일출까지"로 바뀝니다. 랩 4칸은 설정에서 다시 고를 수 있습니다.

## 화면 색

기본은 자동입니다. 540 의 색상 모드가 낮이면 흰 배경, 밤이면 검은 배경이 됩니다. 530 과 830 은 데이터필드 배경색을 따릅니다.
데이터필드 설정 메뉴의 "화면 색"에서 자동, 밝게, 어둡게를 고를 수 있습니다.

## 글꼴

Barlow, Noto Sans KR (SIL Open Font License 1.1)
라이선스 전문: `tools/fonts/OFL-Barlow.txt`, `tools/fonts/OFL-NotoSansKR.txt`. `resources/fonts` 의 비트맵 글꼴도 이 글꼴로 만든 것이라 같은 라이선스를 따릅니다.
