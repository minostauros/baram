# 바람

알림 센터에서 미세먼지와 초미세먼지 농도를 한눈에 확인하세요. 소형·중형 위젯을 제공하며, macOS 14 이상에서 Apple Silicon과 Intel Mac을 지원합니다.

<img src="docs/screenshots/app.png" alt="바람 앱에서 서울의 미세먼지와 초미세먼지 확인" width="548">

<img src="docs/screenshots/widget-small.png" alt="소형 미세먼지 위젯" width="165"> <img src="docs/screenshots/widget-medium.png" alt="중형 미세먼지 위젯" width="345">

## 설치하고 위젯 추가하기

1. [GitHub Releases](https://github.com/minostauros/baram/releases/latest)에서 macOS용 ZIP을 내려받으세요.
2. 압축을 풀고 **Baram.app**을 **응용 프로그램** 폴더로 옮긴 뒤 한 번 열어 주세요.
3. 메뉴 막대 오른쪽의 날짜와 시간을 클릭하세요. 알림 센터 아래 **위젯 편집**에서 **Baram** 또는 **바람**을 찾아 원하는 크기를 추가하세요.
4. 위젯을 우클릭하고 **미세먼지 편집**에서 지역을 바꿀 수 있습니다.

### 첫 실행이 차단되는 경우

GitHub 배포본에는 Apple Developer ID 서명과 공증이 없어, macOS에서 처음 열 때 실행 허용을 요청할 수 있습니다. 위 릴리스 페이지에서 직접 내려받은 파일인지 확인한 뒤, **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 선택하세요. 이 허용은 바람에만 적용됩니다. [Apple 공식 안내](https://support.apple.com/ko-kr/102445)

## 지역과 측정소 고르기

기본 화면은 선택한 지역의 **Open-Meteo 추정치**를 보여줍니다. 별도 가입이나 키 입력 없이 바로 쓸 수 있습니다.

동네 측정소의 **실측값**을 보고 싶다면 [공공데이터포털](https://www.data.go.kr/data/15073861/openapi.do)에서 에어코리아 서비스 키를 발급받아 앱 오른쪽 위 톱니바퀴에서 저장하세요. 측정소 이름이나 주소로 검색할 수 있습니다. 위젯에서 **앱에서 선택한 위치 또는 측정소 사용**을 켜면 앱에서 고른 곳을 표시합니다.

**현재 위치 사용**을 누르면 macOS가 위치 권한을 요청합니다. 가까운 곳은 Mac에서 계산하며, 선택한 지역이나 측정소만 저장합니다. 위치 권한 없이도 직접 고를 수 있습니다.

## 직접 빌드하기

Mac에 Xcode를 설치하고 한 번 실행해 초기 설정을 마치세요. 그런 다음 터미널에서 아래 명령을 실행하세요.

```sh
git clone https://github.com/minostauros/baram.git
cd baram
./Scripts/build-local.sh
```

완성된 앱은 `build/Baram.app`에 있습니다. **응용 프로그램** 폴더로 옮긴 뒤 위 설치 안내와 같은 방법으로 위젯을 추가하면 됩니다.

[MIT 라이선스](LICENSE) · [개발·배포 안내](AGENTS.md)
