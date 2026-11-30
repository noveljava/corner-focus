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

            VStack(spacing: 4) {
                Text(status).font(.subheadline).foregroundStyle(.secondary)
                Text(Controller.timeString(model.seconds))
                    .font(.system(size: 54, weight: .medium, design: .rounded)).monospacedDigit()
                    .accessibilityLabel("남은 시간 \(model.seconds / 60)분 \(model.seconds % 60)초")
                HStack {
                    if model.timer.session == nil {
                        Button("집중 시작") { model.start(.focus(name)) }
                            .buttonStyle(.borderedProminent).disabled(name.isEmpty || model.storageError != nil)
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
