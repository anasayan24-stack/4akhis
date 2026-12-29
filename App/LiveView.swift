import SwiftUI

struct LiveView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var live: LiveSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var options=false
    @State private var until=Date.distantPast
    @State private var showConsent = false
    @State private var title = ""
    @AppStorage("translationFontSize") private var fontSize = 22.0
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    @State private var showOriginal = false
    @State private var follow = true
    private var canSave: Bool { !live.busy && live.segments.contains(where: { !$0.isGap }) && !live.demo && !live.saved }
    private var status: String {
        if live.starting { return "Wird vorbereitet …" }
        if live.recording { return "Hört zu · \(live.queued) Abschnitte warten" }
        if live.processing { return "Letzte Abschnitte werden übersetzt …" }
        if live.saved { return "Im Archiv gespeichert" }
        if live.demo { return "Beispiel · keine Aufnahme" }
        return "Bereit"
    }
    var body: some View {
        Group {
            if dynamicType.isAccessibilitySize {
                // At accessibility text sizes the entire page can scroll; the transcript is never squeezed out.
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) { header; Divider(); transcriptContent; Divider(); controls }
                    }.onChange(of: live.segments.count) { old, new in
                        if follow && new > old { withAnimation(reduceMotion ? nil : Motion.fade) { proxy.scrollTo("end", anchor: .bottom) } }
                    }.onChange(of: follow) { _, enabled in
                        if enabled { withAnimation(reduceMotion ? nil : Motion.fade) { proxy.scrollTo("end", anchor: .bottom) } }
                    }
                }
            } else {
                VStack(spacing: 0) { header; Divider(); transcript; Divider(); controls }
            }
        }
        .background(Theme.background).foregroundStyle(Theme.foreground).tint(Theme.accent)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented:$options) { SpeechOptions(until:$until) }
        .confirmationDialog("Aufnahme starten?", isPresented: $showConsent, titleVisibility: .visible) {
            Button("Ich habe die Erlaubnis – starten") {
                // Feedback for the confirmed tap BEFORE the recording session begins.
                // Never force haptics or sound while the microphone is capturing.
                Haptics.soft()
                Task { await live.start(server: state.data.preferences.server, token: SecureCode.read(),duration:until > Date() ? max(1,Int(until.timeIntervalSinceNow)) : 60) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(live.route.notice + " Hole die Erlaubnis aller Beteiligten ein. Die App speichert kein Roh-Audio. Ein neues Gespräch ersetzt ungespeicherte Abschnitte. " + (until > Date() ? "Bis zu 30 Minuten." : "Bis zu 60 Sekunden."))
        }
        .onDisappear { if live.busy { live.stop(flush: false) } }
    }
    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Live-Übersetzung").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Button {options=true} label: {Label(live.route.rawValue+" · Sprache erkennen & Optionen",systemImage:"slider.horizontal.3")}.disabled(live.busy)
            if dynamicType.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { languagePicker; Label("Deutsch", systemImage: "arrow.down").font(.subheadline) }
            } else {
                HStack(spacing: 8) { languagePicker; Image(systemName: "arrow.right").foregroundStyle(Theme.muted).accessibilityHidden(true); Text("Deutsch").font(.subheadline.weight(.semibold)); Spacer(minLength: 0) }
            }
            Text("Sinngemäß · 12 Sekunden Kontext je Abschnitt plus Verarbeitung").font(.caption).foregroundStyle(Theme.muted)
            HStack(spacing: 8) {
                if live.recording {
                    Image(systemName: "record.circle.fill").foregroundStyle(.red).accessibilityHidden(true)
                } else if live.busy {
                    ProgressView().controlSize(.small).accessibilityHidden(true)
                } else {
                    Image(systemName: live.saved ? "checkmark.circle.fill" : "waveform").foregroundStyle(Theme.accent).accessibilityHidden(true)
                }
                Text(status).font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
            }
            .padding(12).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            // Animate the recording state, not the queue count or incoming words.
            .animation(reduceMotion ? nil : Motion.fade, value: live.recording)
            .animation(reduceMotion ? nil : Motion.fade, value: live.saved)
            if !live.message.isEmpty { Text(live.message).font(.caption).foregroundStyle(Theme.accent) }
        }.padding(.horizontal, 20).padding(.vertical, 12)
    }
    private var languagePicker: some View {
        Picker("Quellsprache", selection: $live.language) {
            ForEach(SourceLanguage.allCases) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.menu).labelsHidden().disabled(live.busy)
            .accessibilityLabel("Quellsprache")
            .onChange(of: live.language) { _, _ in if !live.busy { Haptics.selection() } }
    }
    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                transcriptContent
            }
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: live.segments.count) { old, new in
                guard follow, new > old else { return }
                withAnimation(reduceMotion ? nil : Motion.fade) { proxy.scrollTo("end", anchor: .bottom) }
            }
            .onChange(of: follow) { _, enabled in
                if enabled { withAnimation(reduceMotion ? nil : Motion.fade) { proxy.scrollTo("end", anchor: .bottom) } }
            }
        }
    }
    private var transcriptContent: some View {
        LazyVStack(alignment: .leading, spacing: 20) {
            if live.segments.isEmpty {
                ContentUnavailableView("Bereit zum Zuhören", systemImage: "waveform", description: Text("Die deutsche Übersetzung erscheint hier, sobald du startest."))
                    .padding(.vertical, 16)
            }
            ForEach(live.segments) { s in
                VStack(alignment: .leading, spacing: 8) {
                    Text(s.timestamp, style: .time).font(.caption).foregroundStyle(Theme.muted)
                    Text(s.german).font(.system(size: CGFloat(fontSize) * typeScale)).foregroundStyle(s.isGap ? Theme.accent : Theme.foreground)
                        .lineSpacing(5).textSelection(.enabled)
                    if showOriginal && !s.original.isEmpty {
                        Text(s.original).font(.subheadline).foregroundStyle(Theme.muted).textSelection(.enabled)
                            .transition(.opacity)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).id(s.id)
            }
            Color.clear.frame(height: 1).id("end").accessibilityHidden(true)
        }.padding(20)
    }
    private var controls: some View {
        VStack(spacing: 10) {
            // Menu uses native presentation and keeps the main reading view quiet and spacious.
            HStack {
                Menu {
                    Button { fontSize = max(16, fontSize - 2) } label: { Label("Schrift verkleinern", systemImage: "textformat.size.smaller") }.disabled(fontSize <= 16)
                    Button { fontSize = min(38, fontSize + 2) } label: { Label("Schrift vergrößern", systemImage: "textformat.size.larger") }.disabled(fontSize >= 38)
                    Button("Schrift zurücksetzen") { fontSize = 22 }
                } label: { Label("Text", systemImage: "textformat.size").frame(minHeight: 44) }
                Spacer(minLength: 4)
                Button {
                    withAnimation(reduceMotion ? nil : Motion.fade) { showOriginal.toggle() }
                    if !live.busy { Haptics.selection() }
                } label: {
                    Image(systemName: showOriginal ? "text.bubble.fill" : "text.bubble").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Originaltext").accessibilityValue(showOriginal ? "Eingeblendet" : "Ausgeblendet")
                Button {
                    follow.toggle()
                    if !live.busy { Haptics.selection() }
                } label: {
                    Image(systemName: follow ? "arrow.down.circle.fill" : "arrow.down.circle").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Automatisch scrollen").accessibilityValue(follow ? "Ein" : "Aus")
            }
            if live.recording {
                GoldButton(title: "Aufnahme beenden", icon: "stop.fill", destructive: true) { live.stop(); Haptics.soft() }
            } else if live.busy {
                Button("Verarbeitung abbrechen", role: .destructive) { live.stop(flush: false); Haptics.soft() }.frame(minHeight: 44)
            } else if canSave {
                TextField("Titel (optional)", text: $title).textFieldStyle(.roundedBorder)
                GoldButton(title: "Khutba speichern", icon: "bookmark") {
                    guard let sermon = live.sermon(title: title) else { return }
                    let saved = state.saveSermon(sermon)
                    withAnimation(Motion.animation(reduced: reduceMotion)) { live.markSaved(saved); if saved { title = "" } }
                    if saved { Haptics.success() } else { Haptics.warning() }
                }
                Button("Neue Übersetzung starten") { showConsent = true }.frame(minHeight: 44)
            } else {
                GoldButton(title: "Übersetzung starten", icon: "mic") { showConsent = true }
                Button("Beispiel anzeigen – ohne Mikrofon") {
                    withAnimation(reduceMotion ? nil : Motion.fade) { live.example() }
                    Haptics.selection()
                }.font(.subheadline).frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(.regularMaterial)
        .animation(reduceMotion ? nil : Motion.fade, value: canSave)
        .animation(reduceMotion ? nil : Motion.fade, value: live.recording)
    }
}

struct SpeechOptions: View {
    @EnvironmentObject var live:LiveSession
    @EnvironmentObject var state:AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var phase
    @Binding var until:Date
    @StateObject private var probe=LiveSession()
    @State private var input=""
    @State private var output=""
    @State private var status=""
    @State private var busy=false
    @State private var seconds=0
    @State private var reward:Task<Void,Never>?
    private var locked:Bool {busy || probe.busy || seconds>0}
    var body: some View {
        NavigationStack {
            Form {
                Section("Übersetzungsdienst") {
                    Picker("Modus",selection:$live.route) {
                        ForEach(TranslationRoute.allCases,id:\.self) {Text($0.rawValue).tag($0)}
                    }.disabled(locked)
                    Text(live.route.notice)
                    Text("Lokale Erkennung lädt beim ersten Mal ein Modell von Hugging Face. Am besten WLAN verwenden. Die KI-Modi benötigen einen Server unter Mehr.").font(.footnote)
                }
                Section("Sprache erkennen · lokal") {
                    Text("Nur mit Zustimmung der Anwesenden aufnehmen. Die Probe bleibt auf deinem iPhone. Arabische Dialekthinweise basieren auf einzelnen Wörtern.")
                    Button("8 Sekunden zuhören") {
                        status=""
                        Task {await probe.start(server:"",token:"",probe:true)}
                    }.disabled(locked)
                    Button("Mit Al-Ichlās testen") {
                        busy=true;status="Modell laden und Aufnahme prüfen …"
                        Task {
                            defer {busy=false}
                            do {
                                try await LocalRecognizer.shared.prepare()
                                let result=try await LocalRecognizer.shared.sample()
                                probe.identify(result);status=""
                            } catch { status=error.localizedDescription }
                        }
                    }.disabled(locked)
                    Text(status.isEmpty ? probe.message : status).foregroundStyle(Theme.accent)
                    if probe.message.hasPrefix("Vermutlich "+probe.language.rawValue) && status.isEmpty {
                        Button(probe.language.rawValue+" übernehmen") {live.language=probe.language;dismiss()}.disabled(locked)
                    }
                }
                Section("Text eingeben oder diktieren") {
                    Picker("Sprache",selection:$live.language) {
                        ForEach(SourceLanguage.allCases) {Text($0.rawValue).tag($0)}
                    }.disabled(locked)
                    TextField("Dein Text",text:$input,axis:.vertical).lineLimit(2...6)
                    Button(live.route == .free ? "An MyMemory senden" : "Als Text an die KI senden") {
                        busy=true;output="Übersetze …"
                        Task {
                            defer {busy=false}
                            do {
                                var client:TranslationClient?
                                if live.route != .free {client=try TranslationClient(server:state.data.preferences.server,token:SecureCode.read())}
                                let result=try await TextService.translate(input,language:live.language,context:"",client:client)
                                output=result.german
                            } catch {output=error.localizedDescription}
                        }
                    }.disabled(locked || input.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || input.utf8.count>4000)
                    Text(output).textSelection(.enabled)
                }
                Section("Testanzeige · ohne Werbenetzwerk") {
                    Text("Eine Minute pro Start ist frei. Diese Simulation schaltet 30 Minuten Live-Zugang frei. Dienstlimits gelten weiterhin.")
                    if seconds>0 {Text("Anzeige · Heute zählt jeder kleine Schritt.").font(.headline);ProgressView(value:Double(8-seconds),total:8)}
                    Button(until > Date() ? "Freigabe bis "+until.formatted(date:.omitted,time:.shortened) : "Testanzeige ansehen · 8 s") {
                        seconds=8
                        reward=Task {
                            while seconds>0 {
                                do {try await Task.sleep(for:.seconds(1))} catch {return}
                                guard phase == .active,!Task.isCancelled else {return}
                                seconds-=1
                            }
                            until=Date().addingTimeInterval(1800)
                        }
                    }.disabled(locked || until > Date())
                }
            }.navigationTitle("Sprachoptionen").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fertig"){dismiss()} }
            .onChange(of:phase) {_,v in if v != .active {cancel()} }
            .onDisappear {cancel()}
        }
    }
    private func cancel() {
        reward?.cancel();seconds=0
        if probe.busy {probe.stop(flush:false)}
    }
}
