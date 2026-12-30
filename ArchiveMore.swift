import SwiftUI

struct ArchiveView: View {
    @EnvironmentObject var state: AppState
    @State private var search = ""
    var matches: [Sermon] { state.data.sermons.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.text.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        // Native List gives familiar scrolling, search, row highlighting and push navigation.
        List {
            if matches.isEmpty {
                ContentUnavailableView(search.isEmpty ? "Noch keine Khutba" : "Keine Ergebnisse",
                                       systemImage: search.isEmpty ? "book.closed" : "magnifyingglass",
                                       description: Text(search.isEmpty ? "Gespeicherte Übersetzungen findest du hier." : "Versuche einen anderen Suchbegriff."))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(matches) { sermon in
                NavigationLink { SermonDetail(sermon: sermon) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "doc.text").font(.title2).foregroundStyle(Theme.accent).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(sermon.title).font(.headline).foregroundStyle(Theme.foreground)
                                Text(sermon.date.formatted(date: .abbreviated, time: .omitted) + " · " + sermon.language.rawValue)
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        Text(sermon.text).font(.subheadline).lineLimit(3).foregroundStyle(Theme.muted)
                    }.padding(.vertical, 7)
                }.listRowBackground(Theme.surface)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden).background(Theme.background)
        .searchable(text: $search, prompt: "Khutba suchen")
        .navigationTitle("Archiv")
    }
}
struct SermonDetail: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sermon: Sermon
    @State private var selected: Set<Int> = []
    @State private var showDelete = false
    @State private var original = false
    @State private var approved = false
    var candidates: [Int] { NeutralImpulses.suggestions(for: sermon.text) }
    var body: some View {
        Screen {
            Text(sermon.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text("Maschinelle Übersetzung · Kein wörtlich geprüfter religiöser Text").font(.caption).foregroundStyle(Theme.muted)
            SummaryCard(sermon: sermon)
            Toggle("Originaltext anzeigen", isOn: $original)
            Panel {
                ForEach(sermon.segments) { s in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.german).lineSpacing(4).textSelection(.enabled).foregroundStyle(s.isGap ? Theme.accent : Theme.foreground)
                        if original && !s.original.isEmpty {
                            Text(s.original).font(.subheadline).foregroundStyle(Theme.muted).textSelection(.enabled).transition(.opacity)
                        }
                    }
                }
            }.animation(reduceMotion ? nil : Motion.fade, value: original)
            Panel {
                SectionHeading(title: "Wochenimpulse")
                Text("Thematisch vorgeschlagene, vorformulierte Gedanken – keine Zitate des Imams. Wähle die Texte, die eine Woche auf deinem Widget erscheinen dürfen.").font(.subheadline).foregroundStyle(Theme.muted)
                ForEach(candidates, id: \.self) { i in
                    Button {
                        withAnimation(Motion.animation(reduced: reduceMotion)) {
                            if selected.contains(i) { selected.remove(i) } else { selected.insert(i) }
                            approved = false
                        }
                        Haptics.selection()
                    } label: {
                        HStack {
                            Text(NeutralImpulses.safe(i)).foregroundStyle(Theme.foreground)
                            Spacer(minLength: 8)
                            Image(systemName: selected.contains(i) ? "checkmark.circle.fill" : "circle")
                                .font(.title2).foregroundStyle(Theme.accent).accessibilityHidden(true)
                                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(TactileButtonStyle())
                        .accessibilityValue(selected.contains(i) ? "Ausgewählt" : "Nicht ausgewählt")
                    if i != candidates.last { Divider() }
                }
                GoldButton(title: "Für 7 Tage freigeben", icon: "checkmark.seal") {
                    state.approve(selected.sorted())
                    if state.storageError == nil {
                        withAnimation(Motion.animation(reduced: reduceMotion)) { approved = true }
                        Haptics.success()
                    } else { Haptics.warning() }
                }.disabled(selected.isEmpty || approved || state.storageError != nil)
                if approved {
                    Label("Freigegeben. iOS aktualisiert das Widget automatisch nach seinem Zeitplan.", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(Theme.accent).transition(Motion.reveal(reduced: reduceMotion))
                }
            }
            ShareLink(item: sermon.title + "\n\n" + sermon.text) { Label("Übersetzung exportieren", systemImage: "square.and.arrow.up").frame(minHeight: 44) }
            Button("Khutba löschen", role: .destructive) { showDelete = true }.frame(minHeight: 44).disabled(state.storageError != nil)
        }
        .navigationTitle("Khutba").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Diese Übersetzung löschen?", isPresented: $showDelete, titleVisibility: .visible) {
            Button("Endgültig löschen", role: .destructive) {
                state.deleteSermon(sermon.id)
                if state.storageError == nil { Haptics.success(); dismiss() } else { Haptics.warning() }
            }
            Button("Abbrechen", role: .cancel) {}
        }
    }
}
struct QiblaView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.scenePhase) private var phase
    var bearing: Double? { guard let c = state.coords else { return nil }; return PrayerMath.qibla(latitude: c.latitude, longitude: c.longitude) }
    var body: some View {
        Screen {
            Panel {
                SectionHeading(title: "Gebetsrichtung")
                if let b = bearing {
                    let liveHeading = state.data.preferences.manualMunich ? nil : state.heading
                    CompassDial(bearing: b, heading: liveHeading,
                                accuracy: liveHeading == nil ? nil : state.headingAccuracy)
                    Text("\(Int(b.rounded()))° von geografisch Nord").font(.title2.bold()).monospacedDigit().frame(maxWidth: .infinity)
                    Text(liveHeading == nil ? "Statische Nordreferenz · kein genauer Live-Kompass verfügbar" : "Richte die Spitze des iPhones entlang des Pfeils aus.")
                        .font(.subheadline).foregroundStyle(Theme.muted).frame(maxWidth: .infinity, alignment: .center).multilineTextAlignment(.center)
                } else {
                    ContentUnavailableView("Standort erforderlich", systemImage: "location.slash", description: Text("Wähle einen Standort, um die Richtung zu bestimmen."))
                }
                GoldButton(title: "Aktuellen Standort verwenden", icon: "location") { state.requestLocation() }
                NavigationLink("Ort manuell wählen") {ManualLocation()}.frame(minHeight: 44)
                Text("Magnetfelder, Metall und ungenaue Sensoren können die Anzeige beeinflussen. Die Orientierung ist eine Näherung.").font(.caption).foregroundStyle(Theme.muted)
            }
        }.navigationTitle("Qibla")
            .onAppear { if phase == .active { state.startCompass() } }
            .onDisappear { state.stopCompass() }
            .onChange(of: phase) { _, value in
                if value == .active { state.startCompass() } else { state.stopCompass() }
            }
    }
}
private struct CompassDial: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let bearing: Double
    let heading: Double?
    let accuracy: Double?
    @State private var angle = 0.0
    @State private var aligned = false
    @State private var wasLive = false
    @State private var lastAlignmentFeedback = Date.distantPast
    private var relative: Double { bearing - (heading ?? 0) }
    private var sample: Sample { Sample(relative: relative, heading: heading, accuracy: accuracy) }
    private struct Sample: Equatable { let relative: Double; let heading: Double?; let accuracy: Double? }
    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                ZStack {
                    Circle().fill(Theme.background)
                    Circle().strokeBorder(Theme.accent.opacity(aligned ? 0.8 : 0.25), lineWidth: aligned ? 2 : 1)
                    ForEach(0..<36) { i in
                        Capsule().fill(Theme.accent.opacity(i % 3 == 0 ? 0.85 : 0.3))
                            .frame(width: 2, height: i % 3 == 0 ? 12 : 5)
                            .offset(y: -side * 0.43).rotationEffect(.degrees(Double(i) * 10))
                    }
                    Image(systemName: "location.north.fill")
                        .font(.system(size: side * 0.35, weight: .semibold)).foregroundStyle(Theme.accent)
                        .rotationEffect(.degrees(angle))
                    Capsule().fill(Theme.accent).frame(width: 5, height: 15).offset(y: -side * 0.49)
                }.frame(width: side, height: side).frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit).frame(maxWidth: 270).frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            Label(aligned ? "In Richtung Qibla ausgerichtet" : heading == nil ? "Statische Ausrichtung" : "Richtung finden",
                  systemImage: aligned ? "checkmark.circle.fill" : "location.north.circle")
                .font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .onAppear { update(initial: true) }
        .onChange(of: sample) { _, _ in update(initial: false) }
    }
    private func update(initial: Bool) {
        let isLive = heading != nil
        let next = isLive && CompassMotion.aligned(previous: aligned, relativeAngle: relative, accuracy: accuracy)
        let previous = aligned
        let previousLive = wasLive
        // A live-to-static switch is immediate; shortest-arc animation only between valid live samples.
        let animation: Animation? = initial || reduceMotion || !isLive || !wasLive ? nil : .easeOut(duration: 0.18)
        withAnimation(animation) {
            angle += CompassMotion.shortestDelta(from: angle, to: relative)
            aligned = next
        }
        if !initial && previousLive && isLive && next && !previous && Date().timeIntervalSince(lastAlignmentFeedback) > 2.5 {
            Haptics.selection()
            lastAlignmentFeedback = Date()
        }
        wasLive = isLive
    }
}

struct MoreView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var live: LiveSession
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("setupComplete") var complete = false
    @AppStorage("showArabic") var showArabic = true
    @State private var server = ""
    @State private var code = ""
    @State private var feedback = ""
    @State private var confirmClear = false
    var body: some View {
        // Real system Form rows, toggles, menus and navigation, not a replica of Apple Settings.
        Form {
            ProfileSettings()
            Section {
                NavigationLink {RamadanView()} label:{Label("Ramadan & Fasten",systemImage:"moon.stars")}
                NavigationLink { PrayerGuide() } label: { Label("Beten lernen", systemImage:"book") }
                NavigationLink("Gebetswaschung in 3D"){Wudu()}
                NavigationLink("Rezitationen hören"){Listening()}
                NavigationLink { Mosques() } label: { Label("Moscheen in der Nähe", systemImage:"map") }
                NavigationLink { CallSettings() } label: { Label("Gebetsruf & Töne", systemImage:"bell") }
                NavigationLink { ScrollView { SchoolInfo().padding() }.navigationTitle("Rechtsschulen") } label: { Label("Rechtsschulen verstehen",systemImage:"questionmark.circle") }
                NavigationLink { QiblaView() } label: { Label("Qibla-Kompass", systemImage: "location.north.circle") }
            }
            Section {
                Picker("Berechnungsmethode", selection: Binding(get: { state.data.preferences.method }, set: { m in state.preference { $0.method = m } })) {
                    ForEach(PrayerMethod.allCases) { Text($0.rawValue).tag($0) }
                }
                Toggle("Hanafitische Asr-Berechnung", isOn: Binding(get: { state.data.preferences.hanafi }, set: { v in state.preference { $0.hanafi = v } }))
                Stepper("Korrektur: \(state.data.preferences.offset) Min.", value: Binding(get: { state.data.preferences.offset }, set: { v in state.preference { $0.offset = v } }), in: -30...30)
                Button("Standort aktualisieren") { state.requestLocation() }
                NavigationLink("Ort manuell wählen") {ManualLocation()}
            } header: { Text("Gebetszeiten") } footer: {
                Text("Astronomisch berechnete Näherungswerte, keine offizielle Moschee-Tabelle. Bitte lokal abgleichen. Sommerdämmerung wird angenähert; ohne Sonnenaufgang sind keine Zeiten verfügbar.")
            }
            Section {
                Button("Persönliche Einrichtung ändern") { complete = false }.disabled(live.busy)
                Toggle("Koranimpulse mit Arabisch",isOn:$showArabic)
                Toggle("Haptisches Feedback", isOn: $hapticsEnabled)
                    .onChange(of: hapticsEnabled) { _, enabled in if enabled { Haptics.selection() } }
            } header: { Text("Bedienung") } footer: {
                Text("Dezente Rückmeldungen bei wichtigen Aktionen. Die Darstellung folgt Hell/Dunkel und der iOS-Einstellung „Bewegung reduzieren“. Systemhaptik wird weiterhin von iOS gesteuert.")
            }
            Section {
                Toggle("Gebetserinnerungen", isOn: Binding(get: { state.data.preferences.reminders }, set: { v in Task { await state.enableReminders(v) } }))
                Toggle("Bei nicht erfassten Gebeten erinnern", isOn: Binding(get: { state.data.preferences.checkInReminders }, set: { v in state.preference { $0.checkInReminders = v } })).disabled(!state.data.preferences.reminders)
                DisclosureGroup("Widgets hinzufügen") {
                    Text("Sperrbildschirm gedrückt halten → Anpassen → Sperrbildschirm → Widgets hinzufügen → 4akhis. Impulse gibst du im Archiv bei einer Khutba frei.")
                    Text(NeutralImpulses.safe(state.data.approvedIndices.first ?? 0)).font(.headline)
                }
                Toggle("Gebetsfortschritt im Widget teilen", isOn: Binding(get: { state.data.preferences.widgetProgress }, set: { v in state.preference { $0.widgetProgress = v } }))
                Button("Wochenimpulse zurücksetzen") { state.approve([]); if state.storageError == nil { Haptics.success() } else { Haptics.warning() } }
            } header: { Text("Erinnerungen & Widgets") } footer: {
                Text(state.notificationError ?? "Erinnerungen werden für die nächsten vier Tage geplant und beim Öffnen aktualisiert. Sperrbildschirmtexte bleiben neutral.")
            }
            Section {
                TextField("https://dein-server.example", text: $server).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                SecureField("Persönlicher Beta-Code", text: $code).textInputAutocapitalization(.never)
                Button("Verbindung speichern", action: saveConnection).disabled(live.busy)
                if !feedback.isEmpty { Text(feedback).font(.caption).foregroundStyle(Theme.muted) }
            } header: { Text("Live-Übersetzung · Beta-Zugang") } footer: {
                Text("Keine öffentlichen API-Schlüssel eingeben. Nur den zuvor eingerichteten privaten Beta-Code verwenden.")
            }
            Section {
                Button("Beta-Zugang entfernen", role: .destructive) { state.disconnectTranslation(); server = ""; code = ""; feedback = "Zugang entfernt." }.disabled(live.busy)
                Button("Gebete, Fastentage und Archiv löschen", role: .destructive) { confirmClear = true }.disabled(live.busy || state.storageError != nil)
                if let e = state.storageError { Text(e).foregroundStyle(.red) }
            } header: { Text("Datenschutz") } footer: {
                Text("Gebetsverlauf und gespeicherte Übersetzungen liegen lokal auf dem Gerät. Je nach Modus sendest du Text an MyMemory oder Text bzw. Audio über deinen Server an OpenAI. Die App speichert keine Rohaufnahme.")
            }
        }
        .scrollContentBackground(.hidden).background(Theme.background)
        .navigationTitle("Mehr")
        .onAppear { server = state.data.preferences.server; code = SecureCode.read() }
        .confirmationDialog("Alle lokal gespeicherten Gebete, Fastentage und Übersetzungen löschen?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Endgültig löschen", role: .destructive) { state.clearLocalContent(); if state.storageError == nil { Haptics.success() } else { Haptics.warning() } }
            Button("Abbrechen", role: .cancel) {}
        }
    }
    private func saveConnection() {
        do {
            _ = try TranslationClient(server: server, token: code)
            guard SecureCode.save(code) else { feedback = "Zugangscode konnte nicht gesichert werden."; Haptics.warning(); return }
            state.preference { $0.server = server.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard state.storageError == nil else { feedback = "Verbindung konnte nicht vollständig gespeichert werden."; Haptics.warning(); return }
            feedback = "Gespeichert. Verbindung wird beim ersten Start getestet."
            Haptics.success()
        } catch { feedback = error.localizedDescription; Haptics.warning() }
    }
}
