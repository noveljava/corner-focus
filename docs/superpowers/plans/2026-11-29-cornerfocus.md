# CornerFocus Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Use test-driven development. Steps use checkbox syntax.

**Goal:** 메뉴 막대 없이 남은 집중 시간을 표시하고 업무별 집중 시간을 기록하는 맥 앱.
**Architecture:** Foundation 기반 타이머 및 기록 모델과 SwiftUI 조작 창을 분리한다. AppKit의 별도 패널은 시간만 표시한다.
**Tech Stack:** Swift Package Manager, SwiftUI, AppKit, UserNotifications. 전체 Xcode 설치를 전제하지 않는다. 설치된 Apple SDK로 테스트하고 로컬 .app을 패키징한다.
**Spec:** docs/superpowers/specs/2026-11-29-cornerfocus-design.md

## Global Constraints
의존성 및 서버 없음. 기존 한달예산을 수정하지 않는다. 25분 집중과 수동 5분 휴식. 개인용 로컬 앱이며 공개 배포하지 않는다.

## Review Focus
일시정지 누락, 만료 중복, 기록 재시작, 클릭 통과 및 맥 디스플레이 변경, 알림 거부를 아래 작업에서 확인한다.

### 1. 타이머와 기록
파일: Package.swift, Sources/FocusCore/FocusTimer.swift, Sources/FocusCore/FocusHistory.swift, Tests/FocusCoreTests/.
- [x] Clock 입력으로 재개 후 누적 시간, 17분 조기 종료, 25분 자동 완료 1회, 휴식 미기록, 재시작 후 기록 로드, 오늘/주간 집계를 검증하는 테스트를 쓴다.
- [x] swift test로 실패를 확인하고 타이머 상태 전이와 Application Support의 로컬 기록을 구현한다.
- [x] swift test를 다시 실행한다. 날짜 집계는 주입한 달력, 기록은 임시 폴더로 검증한다.

### 2. 맥 화면과 패키징
파일: Sources/CornerFocus/App.swift, Sources/CornerFocus/Overlay.swift, scripts/build-app.sh, README.md.
- [x] SwiftUI에서 업무 선택·타이머 조작·집계를 연결한다. 나머지 앱에 포커스를 넘겨도 표시가 남는 AppKit 패널을 만들고 클릭 이벤트를 받지 않게 한다.
- [x] 앱 번들과 알림을 연결한다. Debug에서만 짧은 타이머를 사용해 순서를 검증하고 정상 기본값은 25/5분으로 유지한다.
- [ ] 맥에서 패키지한 앱으로 메뉴 막대 숨김 상태의 표시, 아래 앱 클릭, 완료 후 숨김과 알림, 종료 후 기록 재열기를 확인한다. 전체 화면과 화면 구성 변경은 실제 확인한 범위만 보고한다. 사용자 설정은 임의 변경하지 않는다.

실행 검증 메모: 디버그 앱의 10초 집중, 일시정지·재개, 자동 종료, 5초 휴식과 재실행 후 기록 복원을 확인했다. 정식 앱의 초기값은 25:00이다. 실제 AppKit 패널의 오른쪽 아래 배치, 입력 통과 설정, 키 포커스 방지와 숨김을 검사했다. 메뉴 막대 자동 숨김 상태에서 다른 앱 클릭, 알림 배너 수신, 전체 화면 및 외부 모니터 변경은 직접 확인하지 않았다.
