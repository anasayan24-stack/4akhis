import SwiftUI
import Combine

@main struct FourAkhisApp: App {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    @StateObject private var state = AppState()
    @StateObject private var live = LiveSession()
    @AppStorage("setupComplete") var complete = false
    @AppStorage("defaultLanguage") var preferred = ""
    var body: some Scene {
        WindowGroup {
            Group {
                if profile == .pending {FirstProfileView()}
                else if complete { RootView() } else { Welcome() }
            }.environmentObject(state).environmentObject(live)
             .onAppear { if let language = SourceLanguage(rawValue: preferred) { live.language = language } }
        }
    }
}
enum Tab: String, Hashable { case home, live, prayers, archive, more }
struct RootView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var live: LiveSession
    @Environment(\.scenePhase) private var phase
    @State private var tab: Tab = {
        switch UserDefaults.standard.string(forKey:"focusArea") ?? "" {
        case FocusArea.translate.rawValue: return .live
        case FocusArea.track.rawValue: return .prayers
        default: return .home
        }
    }()
    private let timer = Timer.publish(every:15,on:.main,in:.common).autoconnect()
    var body: some View {
        // Use the real system tab bar and navigation stacks, including system gestures and transitions.
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab) }.tabItem { Label("Heute", systemImage: "house") }.tag(Tab.home)
            NavigationStack { LiveView() }.tabItem { Label("Live", systemImage: "waveform") }.tag(Tab.live)
            NavigationStack { TrackerView() }.tabItem { Label("Gebete", systemImage: "checkmark.circle") }.tag(Tab.prayers)
            NavigationStack { ArchiveView() }.tabItem { Label("Archiv", systemImage: "book.closed") }.tag(Tab.archive)
            NavigationStack { MoreView() }.tabItem { Label("Mehr", systemImage: "square.grid.2x2") }.tag(Tab.more)
        }
        .tint(Theme.accent)
        .onReceive(timer) { _ in if phase == .active { state.refresh() } }
        .onChange(of: phase) { _, value in
            if value == .background { live.stop(flush: false); state.stopLocation() }
            else if value == .active { state.refresh(); state.resumeLocation() }
        }
        .onAppear { state.refresh(); state.resumeLocation() }
        .safeAreaInset(edge: .top) {
            if let error = state.storageError {
                Text(error).font(.caption).padding(10).frame(maxWidth: .infinity)
                    .foregroundStyle(.white).background(Color(red: 0.64, green: 0.12, blue: 0.17))
            }
        }
    }
}
struct HomeView: View {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    @EnvironmentObject var state: AppState
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var tab: Tab
    @Namespace private var navigationMotion
    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(profile.greeting).font(.largeTitle.weight(.bold)).tracking(-1.3).foregroundStyle(Theme.accent)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Image(systemName: "moon.stars").font(.title2).foregroundStyle(Theme.accent).accessibilityHidden(true)
                }
                
                Text(state.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.subheadline).foregroundStyle(Theme.muted)
            }
            ShortcutsView(tab:$tab)
            NavigationLink {RamadanView()} label:{
                Label("Ramadan & Fasten",systemImage:"moon.stars.fill").frame(maxWidth:.infinity,minHeight:46).modifier(GlassLink())
            }
            HStack {
                NavigationLink("Wudu"){Wudu()}
                Spacer()
                NavigationLink("Rezitationen"){Listening()}
                Spacer()
                NavigationLink("Gebetsguide"){PrayerGuide()}
            }.font(.subheadline).frame(minHeight:44)
            if let next = state.next {
                let todayTimes = state.times
                prayerHero(next)
                Panel {
                    SectionHeading(title: "Gebetszeiten heute")
                    ForEach(todayTimes) { p in
                        HStack(spacing: 12) {
                            Image(systemName: p.prayer.icon).frame(width: 26).foregroundStyle(Theme.accent)
                            Text(p.prayer.rawValue)
                            Spacer(minLength: 4)
                            Text(p.time, style: .time).monospacedDigit()
                        }.accessibilityElement(children: .combine)
                        if p.id != todayTimes.last?.id { Divider() }
                    }
                    Text(state.data.preferences.manualMunich ? state.data.preferences.chosen.name+" · berechnete Zeiten" : "Standort · berechnete Zeiten")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            } else {
                Panel {
                    SectionHeading(title: "Gebetszeiten")
                    Text("Wähle deinen Standort, um Gebetszeiten zu berechnen.")
                    GoldButton(title: "Standort freigeben", icon: "location") { state.requestLocation() }
                    NavigationLink("Ort manuell wählen") {ManualLocation()}
                    Text(state.locationStatus).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            GoldButton(title: "Live-Übersetzung öffnen", icon: "waveform") { Haptics.soft(); tab = .live }
            Panel {
                HStack {
                    SectionHeading(title: "Deine Gebete heute")
                    Spacer(minLength: 4)
                    Text("\(state.completed.count)/5").font(.headline.monospacedDigit()).foregroundStyle(Theme.accent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicType.isAccessibilitySize ? 94 : 52), spacing: 8)], spacing: 10) {
                    ForEach(Prayer.allCases) { p in
                        VStack(spacing: 6) {
                            Image(systemName: state.completed.contains(p) ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                            Text(p.rawValue).font(.caption)
                        }.frame(maxWidth: .infinity).foregroundStyle(Theme.accent)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(p.rawValue)
                            .accessibilityValue(state.completed.contains(p) ? "Erfasst" : "Nicht erfasst")
                    }
                }
                Button("Gebete erfassen") { Haptics.selection(); tab = .prayers }.frame(minHeight: 44)
            }
            VerseCard()
            if dynamicType.isAccessibilitySize {
                VStack(spacing: 12) { qiblaLink; archiveLink }
            } else {
                HStack(spacing: 12) { qiblaLink; archiveLink }
            }
        }.toolbar(.hidden, for: .navigationBar)
    }
    private func prayerHero(_ p: PrayerTime) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Nächstes Gebet").font(.subheadline.weight(.medium)).foregroundStyle(Theme.gold)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(p.prayer.rawValue).font(.largeTitle.bold())
                    Text(p.time, style: .time).font(.title2.weight(.medium)).monospacedDigit()
                }
                Spacer(minLength: 4)
                Image(systemName: p.prayer.icon).font(.system(.largeTitle)).foregroundStyle(Theme.gold).accessibilityHidden(true)
            }
            HStack(spacing: 6) {
                Image(systemName: "clock").accessibilityHidden(true)
                Text("Noch")
                Text(p.time, style: .timer).monospacedDigit()
            }.font(.subheadline).foregroundStyle(Theme.gold)
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(Theme.cream)
        .background(Theme.forest.gradient, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .combine)
    }
    private var qiblaLink: some View {
        NavigationLink {
            if #available(iOS 18.0, *), !reduceMotion {
                QiblaView().navigationTransition(.zoom(sourceID: "home-qibla", in: navigationMotion))
            } else {
                QiblaView()
            }
        } label: {
            if #available(iOS 18.0, *), !reduceMotion {
                qiblaCard.matchedTransitionSource(id: "home-qibla", in: navigationMotion)
            } else {
                qiblaCard
            }
        }.buttonStyle(TactileButtonStyle())
    }
    private var qiblaCard: some View {
        Panel {
            Image(systemName: "location.north.circle").font(.title2).foregroundStyle(Theme.accent)
            Text("Qibla").font(.headline).foregroundStyle(Theme.foreground)
            Text("Gebetsrichtung").font(.caption).foregroundStyle(Theme.muted)
        }
    }
    private var archiveLink: some View {
        Button { Haptics.selection(); tab = .archive } label: {
            Panel { Image(systemName: "book.closed").font(.title2).foregroundStyle(Theme.accent); Text("Meine Khutbas").font(.headline).foregroundStyle(Theme.foreground); Text("Übersetzungen").font(.caption).foregroundStyle(Theme.muted) }
        }.buttonStyle(TactileButtonStyle())
    }
}
struct TrackerView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected = Date()
    @State private var praise: String?
    var body: some View {
        Screen {
            DatePicker("Tag", selection: $selected, in: ...Date(), displayedComponents: .date)
                .onChange(of: selected) { _, _ in praise = nil }
            let key = DayKey.make(selected, calendar: state.calendar)
            let done = state.data.prayers[key] ?? []
            Panel {
                HStack(alignment: .firstTextBaseline) {
                    SectionHeading(title: "Erfasst")
                    Spacer()
                    Text("\(done.count)/5").font(.largeTitle.bold().monospacedDigit()).foregroundStyle(Theme.accent)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                }
                ProgressView(value: Double(done.count), total: 5).tint(Theme.accent)
                    .accessibilityLabel("Erfasste Gebete").accessibilityValue("\(done.count) von 5")
                ForEach(Prayer.allCases) { p in
                    prayerRow(p, done: done)
                    if p != Prayer.allCases.last { Divider() }
                }
                Text(done.count == 5 ? "Alle fünf Gebete erfasst. Bleib beständig!" : done.count >= state.data.preferences.goal ? "Dein persönliches Einstiegsziel ist erreicht." : "Jeder kleine Schritt zählt.")
                    .font(.subheadline).foregroundStyle(Theme.accent)
            }
            if let praise {
                Panel { Label(praise, systemImage: "heart.fill").font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent) }
                    .transition(Motion.reveal(reduced: reduceMotion))
                    .accessibilityElement(children: .combine)
            }
            Panel {
                SectionHeading(title: "Dein persönliches Einstiegsziel")
                Stepper("\(state.data.preferences.goal) von 5", value: Binding(get: { state.data.preferences.goal }, set: { n in state.preference { $0.goal = n } }), in: 1...5)
                Text("Ein Einstiegsziel unterstützt deine Routine. Es ersetzt nicht die fünf Pflichtgebete.").font(.caption).foregroundStyle(Theme.muted)
            }
            Panel {
                SectionHeading(title: "Letzte sieben Tage")
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach((0..<7).reversed(), id: \.self) { days in
                        let date = state.calendar.date(byAdding: .day, value: -days, to: state.now) ?? state.now
                        let count = state.data.prayers[DayKey.make(date, calendar: state.calendar)]?.count ?? 0
                        VStack(spacing: 5) {
                            Text("\(count)").font(.caption.monospacedDigit())
                            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.accent.opacity(count == 0 ? 0.2 : 1)).frame(height: CGFloat(max(1, count * 13)))
                            Text(date.formatted(.dateTime.weekday(.abbreviated))).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(maxWidth: .infinity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
                            .accessibilityValue("\(count) von 5 erfasst")
                    }
                }.frame(minHeight: 100, alignment: .bottom)
                Text("Letzte 30 Tage: \(state.countLastDays(30)) Gebete erfasst").font(.subheadline)
                Text("Nicht erfasst bedeutet nicht automatisch verpasst.").font(.caption).foregroundStyle(Theme.muted)
            }
        }.navigationTitle("Gebetstracker")
    }
    private func prayerRow(_ p: Prayer, done: Set<Prayer>) -> some View {
        let checked = done.contains(p)
        return Button {
            // Animate the changed checkmark, progress and optional praise together; never the whole app.
            withAnimation(Motion.animation(reduced: reduceMotion)) {
                state.toggle(p, on: selected)
                let updated = state.data.prayers[DayKey.make(selected, calendar: state.calendar)] ?? []
                if !checked && state.storageError == nil {
                    praise = updated.count == 5 ? "Alle fünf geschafft – bleib beständig!" : NeutralImpulses.safe(updated.count % NeutralImpulses.phrases.count)
                } else { praise = nil }
            }
            if state.storageError != nil { Haptics.warning() }
            else if !checked && (done.count + 1 == state.data.preferences.goal || done.count + 1 == 5) { Haptics.success() }
            else { Haptics.selection() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: p.icon).frame(width: 26).foregroundStyle(Theme.accent)
                Text(p.rawValue).foregroundStyle(Theme.foreground)
                Spacer()
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(Theme.accent)
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(TactileButtonStyle())
            .accessibilityLabel(p.rawValue)
            .accessibilityValue(checked ? "Erfasst" : "Nicht erfasst")
            .accessibilityHint(checked ? "Erfassung rückgängig machen" : "Als gebetet erfassen")
            .disabled(state.storageError != nil)
    }
}
