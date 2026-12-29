import Foundation

enum Prayer: String, CaseIterable, Codable, Identifiable, Hashable {
    case fajr = "Fajr", dhuhr = "Dhuhr", asr = "Asr", maghrib = "Maghrib", isha = "Isha"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .fajr: return "sun.horizon"
        case .dhuhr: return "sun.max"
        case .asr: return "sun.min"
        case .maghrib: return "sunset"
        case .isha: return "moon.stars"
        }
    }
}
struct PrayerTime: Codable, Identifiable, Equatable {
    let prayer: Prayer
    let time: Date
    var id: Date { time }
}
enum SourceLanguage: String, CaseIterable, Identifiable, Codable, Hashable {
    case arabic = "Arabisch", turkish = "Türkisch", bosnian = "Bosnisch", albanian = "Albanisch"
    case urdu = "Urdu", persian = "Persisch", dari = "Dari", pashto = "Paschtu"
    case kurdish = "Kurmandschi", somali = "Somalisch"
    var id: String { rawValue }
    var code: String {
        switch self {
        case .arabic: return "ar"
        case .turkish: return "tr"
        case .bosnian: return "bs"
        case .albanian: return "sq"
        case .urdu: return "ur"
        case .persian: return "fa"
        case .dari: return "prs"
        case .pashto: return "ps"
        case .kurdish: return "kmr"
        case .somali: return "so"
        }
    }
}
struct TranscriptSegment: Codable, Identifiable, Equatable {
    var id = UUID()
    let original: String
    let german: String
    let timestamp: Date
    var isGap: Bool = false
}
struct Sermon: Codable, Identifiable {
    var id = UUID()
    var title: String
    let date: Date
    let language: SourceLanguage
    let segments: [TranscriptSegment]
    var text: String { segments.map(\.german).joined(separator: "\n\n") }
}
enum NeutralImpulses {
    // All widget prose is selected from this fixed, reviewed corpus, never arbitrary transcript text.
    static let phrases = [
        "Geduld ist auch eine Form von Stärke.",
        "Gute Gewohnheiten wachsen Schritt für Schritt.",
        "Begegne anderen mit Freundlichkeit.",
        "Nimm dir Zeit für das, was wirklich zählt.",
        "Dankbarkeit verändert den Blick auf den Alltag.",
        "Ein kleiner Schritt ist besser als Stillstand.",
        "Hilfsbereitschaft beginnt im Kleinen.",
        "Beständigkeit wächst mit jedem neuen Anfang.",
        "Wähle ruhige Worte in schwierigen Momenten.",
        "Güte zeigt sich in deinen Taten.",
        "Höre aufmerksam zu, bevor du antwortest.",
        "Nutze deine Zeit bewusst.",
        "Verzeihen kann Raum für Neues schaffen.",
        "Behandle andere so, wie du behandelt werden möchtest."
    ]
    static func safe(_ index: Int) -> String { phrases.indices.contains(index) ? phrases[index] : phrases[0] }
    static func suggestions(for text: String) -> [Int] {
        let t = text.lowercased()
        let topics: [(String, [Int])] = [("geduld", [0,8]), ("dank", [4]), ("freund", [2,9]), ("hilfe", [6]), ("zeit", [3,11]), ("vergeb", [12]), ("verzeih", [12]), ("hör", [10]), ("beständig", [1,7])]
        var result: [Int] = []
        for (word, indices) in topics where t.contains(word) {
            for i in indices where !result.contains(i) { result.append(i) }
        }
        // Unmatched themes are not attributed to the sermon; user selects a general impulse.
        for i in [1,5,7,2,6,9,10,11,13] where !result.contains(i) { result.append(i) }
        return Array(result.prefix(7))
    }
}
struct WidgetSnapshot: Codable {
    var times: [PrayerTime] = []
    var completed: Int = 0
    var dayKey: String = ""
    var approvedIndices: [Int] = []
    var approvedAt: Date?
    static let group = "group.de.anasayan.fourakhis"
    static let key = "widgetSnapshot.v1"
    static func load() -> Self {
        guard let data = UserDefaults(suiteName: group)?.data(forKey: key),
              let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }
    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults(suiteName: Self.group)?.set(data, forKey: Self.key) }
    }
    func impulse(on date: Date, calendar: Calendar = .current) -> String {
        guard let start = approvedAt, !approvedIndices.isEmpty,
              let day = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day,
              day >= 0, day < 7 else { return NeutralImpulses.safe(1) }
        return NeutralImpulses.safe(approvedIndices[day % approvedIndices.count])
    }
}
enum DayKey {
    static func make(_ date: Date, calendar: Calendar = .current) -> String {
        let d = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }
}

/// The signed shortest arc prevents the compass from spinning across 0°/360°.
enum CompassMotion {
    static func shortestDelta(from current: Double, to target: Double) -> Double {
        guard current.isFinite, target.isFinite else { return 0 }
        let delta = (target - current).truncatingRemainder(dividingBy: 360)
        if delta > 180 { return delta - 360 }
        if delta < -180 { return delta + 360 }
        return delta
    }
    /// Enter at 4°, leave at 10° so sensor jitter cannot repeatedly trigger haptics.
    static func aligned(previous: Bool, relativeAngle: Double, accuracy: Double?) -> Bool {
        guard let accuracy, accuracy >= 0, accuracy <= 10, relativeAngle.isFinite else { return false }
        return abs(shortestDelta(from: 0, to: relativeAngle)) <= (previous ? 10 : 4)
    }
}
