import SwiftUI
import FocusCore

@main
struct CornerFocusApp: App {
    @NSApplicationDelegateAdaptor(Controller.self) private var controller
    var body: some Scene {
        Window("CornerFocus", id: "timer") {
            TimerView(model: controller)
        }
        .windowResizability(.contentSize)
        Window("활동 기록", id: "activity") {
            ActivityHistoryView(model: controller)
        }
        .defaultSize(width: 900, height: 600)
    }
}

private struct TimerView: View {
    @ObservedObject var model: Controller
    @Environment(\.openWindow) private var openWindow

    private var name: String { model.task.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var status: String {
        guard let session = model.timer.session else { return "집중 준비" }
        if !model.timer.isRunning { return "일시정지" }
        return session == .rest ? "휴식 중" : "집중 중"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                TextField("업무 이름", text: $model.task)
                    .accessibilityLabel("업무 이름")
                Menu("업무 선택") {
                    ForEach(Set(model.records.map(\.task) + ["일반 업무"]).sorted(), id: \.self) { task in
                        Button(task) { model.task = task }
                    }
                }.fixedSize()
            }
            .disabled(model.timer.session != nil)

            HStack {
                Text("집중 시간")
                Spacer()
                TextField("25", text: $model.focusMinutesText)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 48)
                    .accessibilityLabel("집중 시간, 분")
                Text("분")
                Stepper("집중 시간 조절", value: Binding(
                    get: { model.focusMinutes ?? 25 },
                    set: { model.focusMinutesText = String($0) }
                ), in: 1...180)
                .labelsHidden()
                .fixedSize()
            }
            .disabled(model.timer.session != nil)
            if model.focusMinutes == nil {
                Text("1~180 사이의 정수를 입력해 주세요.")
                    .font(.caption).foregroundStyle(.red)
            }

            VStack(spacing: 4) {
                Text(status).font(.subheadline).foregroundStyle(.secondary)
                Text(model.timer.session == nil && model.focusMinutes == nil ? "--:--" : Controller.timeString(model.seconds))
                    .font(.system(size: 54, weight: .medium, design: .rounded)).monospacedDigit()
                    .accessibilityLabel(model.timer.session == nil && model.focusMinutes == nil
                        ? "집중 시간을 입력해 주세요"
                        : "남은 시간 \(model.seconds / 60)분 \(model.seconds % 60)초")
                HStack {
                    if model.timer.session == nil {
                        Button("집중 시작") { model.start(.focus(name)) }
                            .buttonStyle(.borderedProminent)
                            .disabled(name.isEmpty || model.storageError != nil || model.focusMinutes == nil)
                        Button("휴식 시작") { model.start(.rest) }
                    } else {
                        Button(model.timer.isRunning ? "일시정지" : "재개") { model.togglePause() }
                            .buttonStyle(.borderedProminent)
                        Button("종료") { model.stop() }
                    }
                }
            }.frame(maxWidth: .infinity)

            Divider()
            HStack {
                Text("집중 기록").font(.headline)
                Spacer()
                Picker("기간", selection: $model.period) {
                    Text("오늘").tag(Calendar.Component.day)
                    Text("이번 주").tag(Calendar.Component.weekOfYear)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let totals = FocusHistory.totals(model.records, for: model.period, at: context.date, calendar: .autoupdatingCurrent)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if totals.isEmpty {
                            Text("기록된 집중 시간이 없어요.").foregroundStyle(.secondary)
                        }
                        ForEach(totals.keys.sorted(), id: \.self) { task in
                            HStack {
                                Text(task).lineLimit(1)
                                Spacer()
                                let seconds = Int(totals[task, default: 0])
                                Text(seconds < 60 ? "\(seconds)초" : "\(seconds / 60)분").monospacedDigit()
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 78)
            }
            Button("세션 상세 · 앱별 사용 시간") { openWindow(id: "activity") }
                .disabled(model.records.isEmpty)
            if let error = model.storageError {
                Text(error).font(.caption).foregroundStyle(.red)
                Button("다시 시도") { model.reload() }
            }
        }.padding(20).frame(width: 360)
            .onAppear {
                model.reopenWindow = { openWindow(id: "timer") }
            }
    }
}
