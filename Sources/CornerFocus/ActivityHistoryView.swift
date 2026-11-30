import SwiftUI
import FocusCore

struct ActivityHistoryView: View {
    @ObservedObject var model: Controller

    private var records: [FocusRecord] {
        model.records.sorted { ($0.startedAt ?? .distantPast) > ($1.startedAt ?? .distantPast) }
    }

    private var selected: FocusRecord? {
        records.first { $0.id == model.selectedRecordID } ?? records.first
    }

    var body: some View {
        HStack(spacing: 0) {
            List(selection: $model.selectedRecordID) {
                ForEach(records, id: \.id) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.task).lineLimit(1)
                        if let start = record.startedAt {
                            Text(start.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }.tag(record.id)
                }
            }.frame(width: 200)
            Divider()
            if let record = selected {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(record.task).font(.title2.bold())
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                            GridRow {
                                Text("시작")
                                Text(stamp(record.startedAt))
                            }
                            GridRow {
                                Text("종료")
                                Text(stamp(record.endedAt))
                            }
                            GridRow {
                                Text("기록된 시간")
                                Text(duration(record.duration))
                            }
                        }
                        .font(.callout)
                        if let activities = record.activities {
                            Text("앱별 사용 시간").font(.headline)
                            let totals = record.activityTotals
                            ForEach(totals.keys.sorted {
                                if totals[$0] == totals[$1] { return $0.name < $1.name }
                                return totals[$0, default: 0] > totals[$1, default: 0]
                            }, id: \.id) { app in
                                HStack {
                                    Text(app.name)
                                    Spacer()
                                    Text(duration(totals[app, default: 0])).monospacedDigit()
                                    Text(String(format: "%.0f%%", record.duration > 0 ? totals[app, default: 0] / record.duration * 100 : 0))
                                        .foregroundStyle(.secondary).frame(width: 48, alignment: .trailing)
                                }
                            }
                            Text("입력 없는 시간이 3분에 도달하면 마지막 입력부터 복귀까지 자리 비움으로 집계합니다. 일시정지 시간은 합계에서 제외됩니다.")
                                .font(.caption).foregroundStyle(.secondary)
                            Divider()
                            Text("시간순 기록").font(.headline)
                            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                                GridRow {
                                    Text("프로그램")
                                    Text("시작 시각")
                                    Text("종료 시각")
                                    Text("사용 시간")
                                }.font(.caption.bold()).foregroundStyle(.secondary)
                                ForEach(Array(activities.enumerated()), id: \.offset) { _, span in
                                    GridRow {
                                        Text(span.activity.name).lineLimit(2)
                                        Text(stamp(span.interval.start))
                                        Text(stamp(span.interval.end))
                                        Text(duration(span.interval.duration))
                                    }.font(.caption).monospacedDigit()
                                }
                            }
                        } else {
                            Text("이 기록에는 앱별 사용 시간이 저장되어 있지 않아요.")
                                .foregroundStyle(.secondary)
                        }
                    }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text("완료한 집중 세션이 여기에 표시됩니다.")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }.frame(minWidth: 850, minHeight: 450)
    }

    private func stamp(_ date: Date?) -> String {
        date?.formatted(date: .numeric, time: .standard) ?? "기록 없음"
    }

    private func duration(_ value: TimeInterval) -> String {
        let seconds = Int(value.rounded())
        return "\(seconds / 60)분 \(seconds % 60)초"
    }
}
