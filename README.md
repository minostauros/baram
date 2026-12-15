# 바람

macOS 14 이상에서 동작하는 미세먼지 앱과 WidgetKit 위젯입니다. 로컬 빌드는 Apple Silicon과 Intel을 모두 지원합니다.

## 화면

<img src="docs/screenshots/app.png" alt="바람 앱에서 서울의 미세먼지와 초미세먼지 확인" width="548">

<img src="docs/screenshots/widget-small.png" alt="소형 미세먼지 위젯" width="165"> <img src="docs/screenshots/widget-medium.png" alt="중형 미세먼지 위젯" width="345">

## 설치

1. [GitHub Releases](https://github.com/minostauros/baram/releases)에서 macOS용 ZIP을 내려받아 풀고 **Baram.app**을 **응용 프로그램**으로 옮긴 뒤 한 번 엽니다.
2. 메뉴 막대 오른쪽의 날짜와 시간을 클릭하고 알림 센터 아래에서 **위젯 편집**을 엽니다.
3. **Baram** 또는 **바람**을 검색한 뒤 소형 또는 중형 위젯을 알림 센터에 추가합니다.
4. 위젯을 보조 클릭한 뒤 **미세먼지 편집**에서 지역을 고릅니다. 기본 지역은 서울이며 위젯마다 다른 지역을 선택할 수 있습니다.

위젯에 표시된 지역은 앱을 열었을 때도 바로 확인할 수 있습니다. 업데이트 시점은 macOS가 관리합니다. API 요청에 실패하면 최근 저장값을 표시할 수 있으며 4시간이 지난 수치는 숨깁니다.

## 데이터와 등급

- Open-Meteo Air Quality API의 CAMS 전 지구 모델에서 현재 시각의 PM2.5와 PM10 추정 농도를 가져옵니다. 격자 해상도는 약 45 km입니다.
- Open-Meteo는 선택한 대표 지역 좌표로 조회합니다. 무료 Open-Meteo API는 비상업용입니다.
- 앱 표시용 6단계 경계는 WHO 2021년 24시간 평균 권고치와 중간 목표치에서 가져왔습니다. 현재 시각 모델 농도를 넣어 표시용 색상과 상태명을 정합니다.
- macOS가 위젯을 단색으로 표시하는 경우에도 상태명으로 등급을 확인할 수 있습니다.

[Open-Meteo Air Quality API와 CAMS 출처](https://open-meteo.com/en/docs/air-quality-api) · [WHO 대기질 가이드라인](https://www.who.int/publications/b/59593)

## 빌드

Xcode에서 `Baram.xcodeproj`를 열고 **Baram** 타깃을 빌드합니다. 위젯 확장은 앱에 함께 포함됩니다.

Xcode의 GUI용 프레임워크가 로드되지 않는 환경에서는 Xcode에 포함된 Swift 도구를 직접 사용할 수 있습니다. 소스 폴더에서 `./Scripts/build-local.sh`를 실행하면 `build/Baram.app`이 생성됩니다. 로컬 빌드는 임시 서명되며 Apple 공증을 거치는 외부 배포에는 별도의 배포 서명이 필요합니다.

## 에어코리아와 위치 설정

- 앱 오른쪽 위 설정에서 공공데이터포털 **에어코리아 대기오염정보** 활용 신청으로 받은 키를 저장합니다. 이름이나 주소로 측정소를 고르거나 **현재 위치 사용**을 눌러 가까운 측정소를 고릅니다.
- 키를 비워 두면 Open-Meteo 추정치를 표시합니다. 현재 위치를 사용하면 기존 17개 대표 지역 중 가까운 곳을 고릅니다. 위치 권한 없이도 지역을 고를 수 있습니다.
- 위젯의 **앱에서 선택한 위치 또는 측정소 사용**을 켜면 앱에서 마지막으로 선택한 측정소나 현재 위치로 지정한 지역을 사용합니다. 이 설정을 끄면 위젯에서 고른 지역의 모델 추정치를 표시합니다.
- 위치는 버튼을 눌렀을 때 한 번 요청하고 거리 계산은 Mac에서 합니다. 좌표를 저장하거나 인터넷으로 보내지 않습니다. 앱과 위젯은 선택한 장소와 에어코리아 키를 Mac에 보관합니다. 로컬 빌드는 사용자 전용 설정 폴더를 사용하며, 서명된 Xcode 빌드는 App Group을 사용합니다. 외부 요청에는 에어코리아 키와 조회 대상 측정소명, 또는 Open-Meteo의 대표 지역 좌표가 들어갑니다. 키를 지우려면 입력란을 비우고 저장합니다.
- 내장 측정소 목록은 국립환경과학원 2024년 말 공개 자료에서 가져왔습니다. 위치나 명칭이 변경되었거나 폐쇄된 측정소는 실측값이 없을 수 있습니다.

[에어코리아 대기오염정보 API](https://www.data.go.kr/data/15073861/openapi.do) · [측정소 좌표 데이터 출처](https://www.data.go.kr/data/15150453/fileData.do)

서명된 배포용 빌드는 두 타깃의 Signing & Capabilities에서 같은 App Group을 구성하고 필요한 프로비저닝을 적용해야 합니다. App Group 이름을 바꾸면 AirPreferences.group도 같은 이름으로 바꿉니다. [Apple App Group 설정 안내](https://developer.apple.com/documentation/xcode/accessing-app-group-containers)

## 라이선스

바람 소스는 [MIT 라이선스](LICENSE)를 따릅니다. 관측값과 모델 데이터의 이용 조건은 각 제공처에서 확인할 수 있습니다.
