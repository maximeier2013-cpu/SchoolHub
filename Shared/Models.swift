import Foundation

struct Lesson: Codable, Identifiable, Hashable {
    var id: Int; var date: Int; var startTime: Int; var endTime: Int
    var subject: String; var room: String; var teacher: String; var code: String
    var cancelled: Bool { code.lowercased() == "cancelled" }
    var time: String { Self.clock(startTime) + " – " + Self.clock(endTime) }
    static func clock(_ n: Int) -> String { String(format: "%02d:%02d", n / 100, n % 100) }
    var start: Date? {
        var c = Calendar.current.dateComponents([.year,.month,.day], from: Date())
        c.year = date / 10000; c.month = date / 100 % 100; c.day = date % 100
        c.hour = startTime / 100; c.minute = startTime % 100
        return Calendar.current.date(from: c)
    }
}
struct Grade: Codable, Identifiable { var id = UUID(); var subject: String; var value: Double; var weight: Double; var kind: String; var date = Date() }
struct TaskItem: Codable, Identifiable { var id = UUID(); var title: String; var subject: String; var due: Date; var exam: Bool; var done = false }
struct Snapshot: Codable { var lessons: [Lesson] = []; var grades: [Grade] = []; var tasks: [TaskItem] = []; var synced: Date? }
enum SharedStore {
    static let group = "group.de.schoolhub.maxi"
    static var defaults: UserDefaults { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil ? (UserDefaults(suiteName: group) ?? .standard) : .standard }
    static func load() -> Snapshot { (try? JSONDecoder().decode(Snapshot.self, from: defaults.data(forKey: "snapshot") ?? Data())) ?? Snapshot() }
    static func save(_ s: Snapshot) { if let d = try? JSONEncoder().encode(s) { defaults.set(d, forKey: "snapshot") } }
}
func dayNumber(_ date: Date) -> Int { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd"; return Int(f.string(from: date)) ?? 0 }
