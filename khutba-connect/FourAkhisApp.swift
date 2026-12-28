import SwiftUI
import CoreLocation

@main struct FourAkhisApp: App {
    var body: some Scene { WindowGroup { MainView() } }
}
struct MainView: View {
    var body: some View {
        TabView {
            PrayerView().tabItem { Label("Gebete", systemImage: "checkmark.circle") }
            TranslationView().tabItem { Label("Live", systemImage: "mic") }
            QiblaView().tabItem { Label("Qibla", systemImage: "location.north.line") }
        }.tint(.green)
    }
}
struct PrayerView: View {
    let names = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
    @AppStorage("prayerRecords") private var records = "{}"
    @AppStorage("goal") private var goal = 3
    var day: String { Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash).timeZone(.current)) }
    var history: [String:[String]] { (try? JSONDecoder().decode([String:[String]].self, from: Data(records.utf8))) ?? [:] }
    var done: [String] { history[day] ?? [] }
    func toggle(_ name: String) {
        var h = history; var d = done
        if d.contains(name) { d.removeAll { $0 == name } } else { d.append(name) }
        h[day] = d
        if let data = try? JSONEncoder().encode(h) { records = String(decoding: data, as: UTF8.self) }
    }
    var body: some View {
        NavigationStack { Form {
            Section("Heute") {
                ProgressView(value: Double(done.count), total: 5)
                ForEach(names, id: \.self) { n in Button { toggle(n) } label: { Label(n, systemImage: done.contains(n) ? "checkmark.circle.fill" : "circle") } }
                Text(done.count >= goal ? "Dein Einstiegsziel ist erreicht!" : "Jeder kleine Schritt zählt.")
                Stepper("Persönliches Einstiegsziel: \(goal)", value: $goal, in: 1...5)
                Text("Die fünf Pflichtgebete bleiben das langfristige Ziel.").font(.caption)
            }
            Section("Verlauf") { ForEach(history.keys.sorted(by: >), id: \.self) { key in Text("\(key): \(history[key]?.count ?? 0)/5") } }
        }.navigationTitle("4akhis") }
    }
}
struct TranslationView: View {
    let languages = ["Arabisch", "Türkisch", "Bosnisch", "Albanisch", "Urdu", "Persisch", "Dari", "Paschtu", "Kurmandschi", "Somalisch"]
    @State private var language = "Arabisch"
    var body: some View { NavigationStack { Form {
        Picker("Ausgangssprache", selection: $language) { ForEach(languages, id: \.self) { Text($0) } }
        Text("Zielsprache: Deutsch")
        Section("Entwicklungsstand") { Text("Live-Audio und Übersetzungsdienst sind noch nicht angebunden. Es wird kein Audio aufgenommen.") }
    }.navigationTitle("Live-Übersetzung") } }
}
final class CompassModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var heading: Double?
    @Published var status = "Standortfreigabe erforderlich"
    override init() { super.init(); manager.delegate = self }
    func start() { manager.requestWhenInUseAuthorization(); update() }
    func update() { if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways { manager.startUpdatingLocation(); if CLLocationManager.headingAvailable() { manager.startUpdatingHeading() }; status = "Standort wird ermittelt" } else { status = "Bitte Standortzugriff erlauben" } }
    func stop() { manager.stopUpdatingLocation(); manager.stopUpdatingHeading() }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { update() }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { location = locations.last; status = "" }
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) { heading = newHeading.trueHeading >= 0 && newHeading.headingAccuracy >= 0 ? newHeading.trueHeading : nil }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { status = error.localizedDescription }
    var bearing: Double? { guard let c = location?.coordinate else { return nil }; let r = Double.pi/180; let a = c.latitude*r; let b = 21.4225*r; let d = (39.8262-c.longitude)*r; return (atan2(sin(d)*cos(b), cos(a)*sin(b)-sin(a)*cos(b)*cos(d))/r+360).truncatingRemainder(dividingBy: 360) }
}
struct QiblaView: View {
    @StateObject private var model = CompassModel()
    var body: some View { NavigationStack { VStack(spacing: 24) {
        if let b = model.bearing { Text("\(Int(b))° von geografisch Nord"); if let h = model.heading { Image(systemName: "location.north.fill").font(.system(size: 100)).rotationEffect(.degrees(b-h)) } else { Text("Keine zuverlässige Kompassausrichtung verfügbar.") } }
        Text(model.status); Button("Standort aktivieren") { model.start() }; Text("Metall und Magnetfelder können den Kompass beeinflussen.").font(.caption)
    }.padding().navigationTitle("Qibla").onDisappear { model.stop() } } }
}
