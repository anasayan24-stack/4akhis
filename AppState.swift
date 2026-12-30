import Foundation
import SwiftUI
import CoreLocation
import UserNotifications
import WidgetKit
import Security

struct Preferences: Codable {
    var method: PrayerMethod = .mwl
    var hanafi = true
    var offset = 0
    var goal = 3
    var reminders = false
    var checkInReminders = false
    var fixedPlace:FixedPlace?
    var chosen:FixedPlace {fixedPlace ?? FixedPlace.cities[0]}
    var manualMunich = false
    var widgetProgress = false
    var server = ""
}
struct StoredData: Codable {
    var ramadan:RamadanBook?
    var prayers: [String: Set<Prayer>] = [:]
    var sermons: [Sermon] = []
    var preferences = Preferences()
    var approvedIndices: [Int] = []
    var approvedAt: Date?
}
enum SecureCode {
    static let service = "de.anasayan.fourakhis.beta"
    static func read() -> String {
        let q: [String: Any] = [kSecClass as String:kSecClassGenericPassword, kSecAttrService as String:service, kSecAttrAccount as String:"invite", kSecReturnData as String:true, kSecMatchLimit as String:kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&result) == errSecSuccess, let d = result as? Data else { return "" }
        return String(data:d,encoding:.utf8) ?? ""
    }
    static func save(_ value: String) -> Bool {
        let q: [String:Any] = [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"invite"]
        SecItemDelete(q as CFDictionary)
        if value.isEmpty { return true }
        var a = q
        a[kSecValueData as String] = Data(value.utf8)
        a[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(a as CFDictionary,nil) == errSecSuccess
    }
}
@MainActor final class AppState: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var data: StoredData
    @Published private(set) var now = Date()
    @Published private(set) var location: CLLocation?
    @Published private(set) var heading: Double?
    @Published private(set) var headingAccuracy: Double?
    @Published private(set) var locationStatus = "Standort noch nicht freigegeben."
    @Published private(set) var storageError: String?
    @Published private(set) var notificationError: String?
    private let manager = CLLocationManager()
    private let file: URL
    private var requestedLocation = false
    private var compassRequested = false
    private var notificationTask: Task<Void,Never>?
    private var lastWidgetRefresh = Date.distantPast
    override init() {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        file = directory.appendingPathComponent("4akhis-data.json")
        let loaded: StoredData
        var issue: String? = nil
        do {
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            var privateDirectory=directory
            var resourceValues=URLResourceValues(); resourceValues.isExcludedFromBackup=true
            try? privateDirectory.setResourceValues(resourceValues)
            if FileManager.default.fileExists(atPath:file.path) {
                loaded = try JSONDecoder().decode(StoredData.self,from:Data(contentsOf:file))
            } else { loaded = StoredData() }
        } catch { loaded = StoredData(); issue = "Gespeicherte Daten konnten nicht gelesen werden. Bitte nicht weiter bearbeiten, bevor dies geklärt ist." }
        data = loaded
        storageError = issue
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.headingFilter = 3
    }
    var coords: CLLocationCoordinate2D? {
        if data.preferences.manualMunich { return CLLocationCoordinate2D(latitude:data.preferences.chosen.lat,longitude:data.preferences.chosen.lon) }
        return location?.coordinate
    }
    var calendar: Calendar {
        var c = Calendar(identifier:.gregorian)
        if data.preferences.manualMunich { c.timeZone = TimeZone(identifier:"Europe/Berlin") ?? .current }
        return c
    }
    var todayKey: String { DayKey.make(now,calendar:calendar) }
    var completed: Set<Prayer> { data.prayers[todayKey] ?? [] }
    var times: [PrayerTime] { schedule(now) }
    var next: PrayerTime? {
        (times + schedule(calendar.date(byAdding:.day,value:1,to:now) ?? now)).first { $0.time > now }
    }
    func schedule(_ date: Date) -> [PrayerTime] {
        guard let c = coords else { return [] }
        return PrayerMath.schedule(date:date,latitude:c.latitude,longitude:c.longitude,method:data.preferences.method,hanafi:data.preferences.hanafi,offset:data.preferences.offset,calendar:calendar)
    }
    func refresh() {
        let oldDay = todayKey
        now = Date()
        if oldDay != todayKey || now.timeIntervalSince(lastWidgetRefresh)>1800 {
            syncWidgets()
            updateNotifications()
        }
    }
    func countLastDays(_ count:Int) -> Int {
        (0..<count).reduce(0) { total, day in
            let date = calendar.date(byAdding:.day,value:-day,to:now) ?? now
            return total+(data.prayers[DayKey.make(date,calendar:calendar)]?.count ?? 0)
        }
    }
    func resumeLocation() {
        guard !data.preferences.manualMunich, manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways else { return }
        requestedLocation=true; updateLocation()
    }
    func requestLocation() {
        requestedLocation = true
        data.preferences.manualMunich = false
        persist()
        manager.requestWhenInUseAuthorization()
        updateLocation()
    }
    func updateLocation() {
        switch manager.authorizationStatus {
        case .authorizedAlways,.authorizedWhenInUse:
            if requestedLocation {
                manager.startUpdatingLocation()
                if compassRequested && CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }
                locationStatus = "Standort wird ermittelt."
            }
        case .denied,.restricted: locationStatus = "Kein Zugriff. Standort in iOS-Einstellungen freigeben oder Ort wählen."
        default: break
        }
    }
    func stopLocation() {
        requestedLocation = false
        manager.stopUpdatingLocation(); manager.stopUpdatingHeading()
        heading = nil; headingAccuracy = nil
    }
    /// Compass measurements are needed only while the Qibla screen is open.
    func startCompass() {
        compassRequested = true
        if !data.preferences.manualMunich, requestedLocation, CLLocationManager.headingAvailable(),
           manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
            manager.startUpdatingHeading()
        }
    }
    func stopCompass() {
        compassRequested = false
        manager.stopUpdatingHeading()
        heading = nil; headingAccuracy = nil
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { updateLocation() }
    func locationManager(_ manager: CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        guard let l = locations.last, l.horizontalAccuracy >= 0 else { return }
        let changed = location.map { $0.distance(from:l) > 500 } ?? true
        location = l
        locationStatus = "Aktueller Standort"
        if changed { syncWidgets(); updateNotifications() }
    }
    func locationManager(_ manager: CLLocationManager,didUpdateHeading newHeading:CLHeading) {
        guard compassRequested, requestedLocation, !data.preferences.manualMunich else { return }
        headingAccuracy = newHeading.headingAccuracy >= 0 ? newHeading.headingAccuracy : nil
        heading = newHeading.trueHeading >= 0 && newHeading.headingAccuracy >= 0 && newHeading.headingAccuracy <= 25 ? newHeading.trueHeading : nil
    }
    func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) { locationStatus = "Standort vorübergehend nicht verfügbar." }
    func toggle(_ p: Prayer, on date: Date) {
        guard storageError == nil else { return }
        let k = DayKey.make(date,calendar:calendar)
        let previous = data.prayers[k]
        var set = previous ?? []
        if set.contains(p) { set.remove(p) } else { set.insert(p) }
        data.prayers[k] = set
        persist()
        if storageError != nil { data.prayers[k] = previous }
    }
    func preference(_ change: (inout Preferences)->Void) {
        change(&data.preferences)
        if data.preferences.manualMunich { stopLocation(); heading=nil }
        persist()
    }
    func saveSermon(_ sermon:Sermon) -> Bool {
        guard storageError == nil else { return false }
        data.sermons.insert(sermon,at:0); persist()
        if storageError != nil { data.sermons.removeAll { $0.id == sermon.id }; return false }
        return true
    }
    func deleteSermon(_ id:UUID) { data.sermons.removeAll { $0.id == id }; data.approvedIndices = []; data.approvedAt = nil; persist() }
    func approve(_ indices:[Int]) {
        data.approvedIndices = Array(indices.filter { NeutralImpulses.phrases.indices.contains($0) }.prefix(7))
        data.approvedAt = Date()
        persist()
    }
    func updateRamadan(_ b:RamadanBook) {
        guard storageError == nil else {return}
        let old=data.ramadan
        data.ramadan=b
        persist()
        if storageError != nil {data.ramadan=old}
    }
    func clearLocalContent() {
        data.ramadan=nil
        data.prayers = [:]; data.sermons = []; data.approvedIndices = []; data.approvedAt = nil; persist()
    }
    func disconnectTranslation() {
        _ = SecureCode.save(""); data.preferences.server = ""; persist()
    }
    func persist() {
        guard storageError == nil else { return }
        do { try JSONEncoder().encode(data).write(to:file,options:[.atomic,.completeFileProtection]) }
        catch { storageError = "Änderungen konnten nicht sicher gespeichert werden."; return }
        syncWidgets()
        updateNotifications()
    }
    func syncWidgets() {
        let all = (0..<8).flatMap { day -> [PrayerTime] in
            guard let date = calendar.date(byAdding:.day,value:day,to:now) else { return [] }
            return schedule(date)
        }
        let snapshot = WidgetSnapshot(times:all,completed:data.preferences.widgetProgress ? completed.count : -1,dayKey:todayKey,approvedIndices:data.approvedIndices,approvedAt:data.approvedAt)
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
        lastWidgetRefresh = Date()
    }
    func enableReminders(_ enabled:Bool) async {
        if !enabled { preference { $0.reminders = false; $0.checkInReminders = false }; return }
        do {
            let yes = try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.badge,.sound])
            notificationError = yes ? nil : "Mitteilungen sind nicht erlaubt."
            preference { $0.reminders = yes }
        } catch { notificationError = "Mitteilungen konnten nicht aktiviert werden." }
    }
    func updateNotifications() {
        notificationTask?.cancel()
        let enabled = data.preferences.reminders
        let followUp = data.preferences.checkInReminders
        let records = data.prayers
        let c = calendar
        let start = now
        let prayers = (0..<4).flatMap { day in schedule(c.date(byAdding:.day,value:day,to:start) ?? start) }.sorted { $0.time < $1.time }
        notificationTask = Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            center.removePendingNotificationRequests(withIdentifiers:pending.map(\.identifier).filter { $0.hasPrefix("4akhis.") })
            guard enabled else { return }
            for (i,p) in prayers.enumerated() {
                if Task.isCancelled { return }
                let key = DayKey.make(p.time,calendar:c)
                let isDone = records[key]?.contains(p.prayer) ?? false
                if !isDone && p.time > start {
                    await Self.addNotification(center: center, id:"4akhis.start.\(key).\(p.prayer.rawValue)", date:p.time, title:"Zeit für dein Gebet", body:"\(p.prayer.rawValue) – nimm dir einen Moment.")
                }
                // Follow-up is a gentle check-in, not a religious judgement or a claim that the prayer was missed.
                if followUp && !isDone && i+1<prayers.count {
                    let later = prayers[i+1].time.addingTimeInterval(-60)
                    if later > start { await Self.addNotification(center:center,id:"4akhis.check.\(key).\(p.prayer.rawValue)",date:later,title:"Ein kurzer Check-in",body:"\(p.prayer.rawValue) noch nicht erfasst? Aktualisiere deinen Tracker, wenn du möchtest.") }
                }
            }
        }
    }
    private static func addNotification(center:UNUserNotificationCenter,id:String,date:Date,title:String,body:String) async {
        guard date.timeIntervalSinceNow > 1, !Task.isCancelled else { return }
        let content = UNMutableNotificationContent(); content.title = title; content.body = body
        let prefs = UserDefaults.standard
        let mask = (prefs.object(forKey:"callMask") as? Int) ?? 31
        if id.hasPrefix("4akhis.start."), let i = Prayer.allCases.firstIndex(where:{ id.hasSuffix("."+$0.rawValue) }), mask & (1 << i) != 0 {
            switch prefs.integer(forKey:"callMode") {
            case 1: content.sound = .default
            case 2 where CallFile.available: content.sound = UNNotificationSound(named:UNNotificationSoundName(rawValue:CallFile.name))
            default: break
            }
        }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval:max(1,date.timeIntervalSinceNow),repeats:false)
        try? await center.add(UNNotificationRequest(identifier:id,content:content,trigger:trigger))
    }
}
