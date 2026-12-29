import SwiftUI
import MapKit
import CoreLocation

struct GlassLink: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) var solid
    @ViewBuilder func body(content: Content) -> some View {
        if solid { content.background(Theme.surface,in:Capsule()) }
        else if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Theme.accent.opacity(0.13)).interactive(),in:Capsule())
        } else { content.background(.regularMaterial,in:Capsule()) }
    }
}
struct ShortcutsView: View {
    @AppStorage("focusArea") var focus = FocusArea.all.rawValue
    @Binding var tab: Tab
    var body: some View {
        VStack(spacing:12) {
            if focus == FocusArea.learn.rawValue {
                NavigationLink { PrayerGuide() } label: { Label("Gebet Schritt für Schritt",systemImage:"book.fill").frame(maxWidth:.infinity,minHeight:52).modifier(GlassLink()) }
            }
            if focus == FocusArea.times.rawValue {
                NavigationLink { CallSettings() } label: { Label("Gebetsruf einrichten",systemImage:"speaker.wave.2").frame(maxWidth:.infinity,minHeight:52).modifier(GlassLink()) }
            }
            HStack {
                NavigationLink("Gebetswaschung in 3D"){Wudu()}
                NavigationLink("Rezitationen hören"){Listening()}
                NavigationLink { Mosques() } label: { Label("Moscheen",systemImage:"map").frame(maxWidth:.infinity,minHeight:48).modifier(GlassLink()) }
                if focus != FocusArea.learn.rawValue {
                    NavigationLink { PrayerGuide() } label: { Label("Beten lernen",systemImage:"book").frame(maxWidth:.infinity,minHeight:48).modifier(GlassLink()) }
                }
            }.font(.subheadline.bold())
        }
    }
}

@MainActor final class NearbyPosition: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var message = ""
    var requesting = false
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }
    func locate() {
        requesting = true
        message = "Standort wird ermittelt …"
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways,.authorizedWhenInUse: manager.requestLocation()
        default: requesting = false; message = "Standortzugriff fehlt. Bitte in iOS erlauben."
        }
    }
    func locationManagerDidChangeAuthorization(_ manager:CLLocationManager) {
        if requesting && manager.authorizationStatus != .notDetermined { locate() }
    }
    func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        requesting = false
        guard let last = locations.last, last.horizontalAccuracy >= 0 else { message = "Kein Standort verfügbar."; return }
        location = last
    }
    func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) {
        requesting = false; message = "Standort nicht verfügbar. Bitte erneut versuchen."
    }
}
struct Mosques: View {
    @StateObject private var position = NearbyPosition()
    @EnvironmentObject var state: AppState
    @State private var radius = 5
    @State private var results: [MKMapItem] = []
    @State private var status = ""
    @State private var loading = false
    @State private var waiting = false
    @State private var origin: CLLocation?
    var body: some View {
        Screen {
            Text("Apple Karten sucht nach Moscheen und islamischen Zentren rund um den gewählten Ort. Einträge können fehlen oder veraltet sein.").font(.subheadline)
            Picker("Umkreis",selection:$radius) { ForEach([2,5,10,25],id:\.self) { Text("\($0) km").tag($0) } }.pickerStyle(.segmented).disabled(loading)
                .onChange(of:radius) { _,_ in results = []; status = "" }
            GoldButton(title:"In meiner Nähe suchen",icon:"location") {
                waiting = true
                position.locate()
            }.disabled(loading)
            if state.data.preferences.manualMunich, let c = state.coords {
                Button("Rund um "+state.data.preferences.chosen.name+" suchen") { search(CLLocation(latitude:c.latitude,longitude:c.longitude)) }.disabled(loading)
            }
            if waiting { Text(position.message) }
            if loading { ProgressView("Suche läuft …") }
            Text(status).font(.caption).foregroundStyle(Theme.muted)
            if !results.isEmpty {
                Map {
                    ForEach(results.indices,id:\.self) { i in
                        Marker(results[i].name ?? "Moschee",coordinate:results[i].placemark.coordinate)
                    }
                }.frame(height:230).clipShape(RoundedRectangle(cornerRadius:20))
            }
            ForEach(results.indices,id:\.self) { i in
                let item = results[i]
                Panel {
                    Text(item.name ?? "Moschee").font(.headline)
                    if let origin, let loc = item.placemark.location { Text(String(format:"%.1f km Luftlinie",origin.distance(from:loc)/1000)) }
                    Text(item.placemark.title ?? "").font(.subheadline)
                    Button("In Karten öffnen") { item.openInMaps() }
                }
            }
        }.navigationTitle("Moscheen")
        .onReceive(position.$location) { loc in if waiting, let loc { search(loc) } }
        .onDisappear { waiting = false }
    }
    func search(_ center: CLLocation) {
        waiting = false; loading = true; results = []; origin = center; status = ""
        let meters = Double(radius)*1000
        Task { @MainActor in
            var found: [(MKMapItem,Double)] = []
            var failures = 0
            for phrase in ["Moschee","Mosque","Islamisches Zentrum","Cami"] {
                let request = MKLocalSearch.Request()
                request.naturalLanguageQuery = phrase
                request.region = MKCoordinateRegion(center:center.coordinate,latitudinalMeters:meters*2,longitudinalMeters:meters*2)
                request.resultTypes = .pointOfInterest
                do {
                    let response = try await MKLocalSearch(request:request).start()
                    for item in response.mapItems {
                        guard let point = item.placemark.location else { continue }
                        let distance = center.distance(from:point)
                        if distance <= meters && !found.contains(where: { $0.0.name == item.name && ($0.0.placemark.location?.distance(from:point) ?? 999) < 70 }) { found.append((item,distance)) }
                    }
                } catch { failures += 1 }
            }
            results = found.sorted { $0.1 < $1.1 }.map { $0.0 }
            loading = false
            status = failures == 4 ? "Keine Ergebnisse verfügbar. Prüfe Verbindung oder Umkreis." : "\(results.count) Treffer · nach Entfernung" + (failures > 0 ? " · Teilergebnis" : "")
        }
    }
}
