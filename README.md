# CornerFocus

맥 화면 오른쪽 아래에서 남은 집중 시간을 확인하고 업무별 시간을 기록하는 개인용 타이머입니다.

## 실행

Finder에서 `dist/CornerFocus.app`을 엽니다. 앱을 직접 빌드하려면 프로젝트 폴더에서 다음 명령을 실행하세요. macOS 13 이상과 Swift 도구가 필요합니다.

```sh
./scripts/build-app.sh
open dist/CornerFocus.app
```

업무 이름을 입력하거나 이전 업무를 선택하고 **집중 시작**을 누르세요. 25분 동안 모서리에 남은 시간이 표시됩니다. 일시정지하면 모서리 표시가 사라지고, 재개하면 다시 나타납니다. 창을 닫아도 타이머는 계속 동작합니다. Dock의 앱 아이콘으로 창을 다시 열 수 있습니다.

**종료**를 누르거나 앱을 정상 종료하면 그때까지 실제로 집중한 시간이 저장됩니다. **휴식 시작**은 5분 휴식을 시작합니다. 완료 알림은 macOS 알림 권한을 따릅니다. 오늘과 이번 주 기록은 시스템 달력을 따르며, 자정을 걸친 집중 시간은 날짜별로 나뉩니다.

기록 파일은 `~/Library/Application Support/CornerFocus/history.json`에 저장됩니다.

집중·휴식 시간이 완료되면 코너에 `✓ 완료`가 나타나고, 은은한 민트빛 효과와 함께 약 2.6초에 걸쳐 사라집니다. macOS의 ‘동작 줄이기’를 사용하면 완료 문구를 잠시 표시합니다.

## 개발 검증

Swift Testing이 포함된 도구 체인으로 `swift test`를 실행하세요. 이 맥의 Command Line Tools에서는 Swift Testing 플러그인 경로를 지정합니다. 테스트 번들은 파일 동기화의 영향을 받지 않도록 임시 폴더에 빌드합니다.

```sh
swift test --disable-xctest --scratch-path "$(mktemp -d)" \
  -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
./scripts/build-app.sh debug
open .build/debug-app/CornerFocus.app --args --short-session
```

짧은 세션은 디버그 앱에서 집중 10초와 휴식 5초를 사용합니다. 이 모드에서는 기록을 `CornerFocus-Debug` 폴더에 따로 저장합니다.
