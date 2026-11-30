import Foundation

public struct FocusRecord: Codable {
    public let id: UUID
    public let task: String
    public let segments: [DateInterval]

    public init(task: String, segments: [DateInterval]) {
        id = UUID()
        self.task = task
        self.segments = segments
    }
}

public struct FocusHistory {
    public let url: URL
    public init(url: URL) { self.url = url }

    public func load() throws -> [FocusRecord] {
        do {
            return try JSONDecoder().decode([FocusRecord].self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return []
        }
    }

    public func append(_ record: FocusRecord) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: [], error: &coordinationError) { location in
            do {
                var records = try FocusHistory(url: location).load()
                guard !records.contains(where: { $0.id == record.id }) else { return }
                records.append(record)
                try JSONEncoder().encode(records).write(to: location, options: .atomic)
            } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
    }

    public static func totals(_ records: [FocusRecord], for component: Calendar.Component,
                              at date: Date, calendar: Calendar) -> [String: TimeInterval] {
        guard let period = calendar.dateInterval(of: component, for: date) else { return [:] }
        var totals: [String: TimeInterval] = [:]
        for record in records {
            let duration = record.segments.reduce(0) { $0 + ($1.intersection(with: period)?.duration ?? 0) }
            if duration > 0 { totals[record.task, default: 0] += duration }
        }
        return totals
    }
}
