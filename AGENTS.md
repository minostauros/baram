# 바람 개발 안내

바람은 macOS 14 이상을 지원하는 SwiftUI 앱과 WidgetKit 확장입니다. 사용자용 설치와 설정 안내는 [README.md](README.md)에 있습니다.

## 코드와 동작

- [App/BaramApp.swift](App/BaramApp.swift)는 앱 화면, 키·측정소 설정, 한 번만 요청하는 위치 조회를 담당합니다.
- [Widget/BaramWidget.swift](Widget/BaramWidget.swift)는 위젯별 지역 설정과 소형·중형 위젯의 표시 및 갱신을 담당합니다. 정상 조회 뒤 60분, 조회 실패 또는 저장값 사용 시 20분 뒤 갱신을 요청합니다. 실제 갱신은 WidgetKit이 예약합니다.
- [Shared/](Shared/)에는 데이터 조회, 설정 저장, 지역, 등급과 색이 있습니다. 앱과 위젯은 `Particle.allCases`의 PM10 → PM2.5 순서와 같은 등급 경계를 사용합니다.
- 키가 없으면 Open-Meteo의 CAMS 추정치를 가져옵니다. 키와 측정소가 있으면 에어코리아 시간별 실측값을 사용합니다. 출처 표기를 유지하고, 조회 실패 시 같은 지점의 유효한 저장값만 사용하세요. 4시간이 지난 값은 표시에서 제외합니다.
- 등급은 현재 표시 농도에 WHO 2021년 24시간 권고치와 중간 목표치를 참고해 붙인 앱 표시용 단계입니다. 수치의 평균 기간과 출처가 바뀌면 라벨과 안내도 함께 갱신하세요. [WHO 대기질 지침](https://www.who.int/publications/b/59593) · [Open-Meteo 대기질 API](https://open-meteo.com/en/docs/air-quality-api)

## 위치와 비공개 데이터

- **현재 위치 사용**에서만 위치 권한을 요청합니다. Mac에서 거리를 계산하고 선택한 대표 지역이나 측정소 이름만 설정에 저장합니다. 사용자의 실제 좌표는 저장하거나 전송하지 마세요.
- 내장 목록은 국립환경과학원의 2024년 말 공개 자료에서 가져왔습니다. 목록을 갱신할 때는 기준일과 출처를 함께 갱신하세요. [측정소 목록 출처](https://www.data.go.kr/data/15150453/fileData.do) · [에어코리아 실측값 API](https://www.data.go.kr/data/15073861/openapi.do)
- 에어코리아 키는 사용자 입력으로 받습니다. 테스트는 임시 설정이나 별도 번들 식별자로 격리하세요. API 키, 실제 사용자 설정, 개인 경로 및 위치가 들어간 화면을 커밋하거나 로그·릴리스에 포함하지 마세요. 공개 스크린샷에는 기본 지역 또는 예시 데이터를 사용하세요.

## 빌드와 확인

```sh
./Scripts/build-local.sh
codesign --verify --deep --strict build/Baram.app
```

- [Scripts/build-local.sh](Scripts/build-local.sh)는 Xcode 도구로 arm64와 x86_64를 함께 빌드하고 App Intents 메타데이터를 생성합니다. 결과는 `build/Baram.app`입니다. 첫 번째 인자로 출력 폴더를 바꿀 수 있습니다.
- 임시 서명 빌드에서 앱은 `~/Library/Application Support/kr.baram.air/`에 설정을 쓰고, 위젯은 해당 폴더를 읽습니다. Xcode에서 Apple 개발자 서명으로 빌드할 때는 앱과 위젯에 동일한 App Group과 프로비저닝을 지정하세요. 그룹 이름을 바꾸면 [AirPreferences](Shared/AirQuality.swift)의 그룹 이름도 맞추세요. [Apple App Group 안내](https://developer.apple.com/documentation/xcode/accessing-app-group-containers)
- 앱과 소형·중형 위젯에서 키 없는 모델 조회, 에어코리아 실측값, 설정 공유, 위치 미허용 시 직접 선택을 확인하세요. 사용자에게 설치된 앱과 테스트 빌드가 같은 번들 ID로 동시에 등록되지 않도록 하세요.

## CI와 릴리스

- [빌드 워크플로](.github/workflows/build.yml)는 main 푸시, PR, 수동 실행에서 앱·위젯의 서명과 아키텍처를 확인하고 ZIP과 SHA-256 파일을 업로드합니다.
- 릴리스 버전과 빌드 번호는 [Xcode 프로젝트](Baram.xcodeproj/project.pbxproj)와 [로컬 빌드 스크립트](Scripts/build-local.sh)에서 함께 변경하세요.
- 릴리스할 커밋의 CI가 성공하면 같은 커밋에 `vX.Y.Z` 태그를 붙이고, 그 실행에서 생성한 ZIP과 SHA-256을 릴리스에 첨부하세요. 현재 GitHub 배포본은 임시 서명 빌드입니다. Apple Developer ID 서명과 공증을 적용하면 README의 첫 실행 안내도 갱신하세요.
