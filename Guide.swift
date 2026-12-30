import SwiftUI
import AVFoundation
import UIKit

enum Pose: String { case lift, stand, bow, straight, sit, down }
struct Lesson {
    let pose: Pose
    let title: String
    let ar: String
    let de: String
    init(_ p:Pose,_ name:String,_ arabic:String,_ german:String) {
        pose = p; title = name; ar = arabic; de = german
    }
    static let fatiha = [
        ("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ","Im Namen Allahs, des Allerbarmers, des Barmherzigen."),
        ("الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ","Alles Lob gebührt Allah, dem Herrn der Welten,"),
        ("الرَّحْمَٰنِ الرَّحِيمِ","dem Allerbarmer, dem Barmherzigen,"),
        ("مَالِكِ يَوْمِ الدِّينِ","dem Herrscher am Tag des Gerichts."),
        ("إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ","Dir allein dienen wir, und Dich allein bitten wir um Hilfe."),
        ("اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ","Führe uns den geraden Weg,"),
        ("صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ","den Weg derer, denen Du Gnade erwiesen hast, nicht derer, die Zorn auf sich gezogen haben, und nicht der Irrenden.")
    ]
    static func units(_ prayer:Prayer) -> Int {
        switch prayer { case .fajr: return 2; case .maghrib: return 3; default: return 4 }
    }
    static func sequence(_ prayer:Prayer) -> [Lesson] {
        let n = units(prayer)
        var steps = [Lesson(.lift,"Absicht fassen und im Stehen beginnen","اللَّهُ أَكْبَرُ","Allah ist größer.")]
        for unit in 1...n {
            let prefix = "Rakʿa \(unit) · "
            if unit > 1 { steps.append(Lesson(.stand,prefix+"Aufstehen","اللَّهُ أَكْبَرُ","Allah ist größer.")) }
            for (i,pair) in fatiha.enumerated() {
                steps.append(Lesson(.stand,prefix+"Al-Fātiha \(i+1)/7",pair.0,pair.1))
            }
            steps.append(Lesson(.stand,prefix+"Nach Al-Fātiha","آمِينَ","Erhöre unser Gebet."))
            if unit <= 2 {
                steps.append(Lesson(.stand,prefix+"Beispiel · Al-Ichlās","قُلْ هُوَ اللَّهُ أَحَدٌ. اللَّهُ الصَّمَدُ. لَمْ يَلِدْ وَلَمْ يُولَدْ. وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ","Sag, Er ist Allah, der Eine. Allah, auf den alle angewiesen sind. Er zeugt nicht und wurde nicht gezeugt. Niemand ist Ihm gleich."))
            }
            steps.append(Lesson(.bow,prefix+"Verbeugen · Hände an die Knie","اللَّهُ أَكْبَرُ","Allah ist größer."))
            for rep in 1...3 { steps.append(Lesson(.bow,prefix+"Rukūʿ · \(rep) von 3","سُبْحَانَ رَبِّيَ الْعَظِيمِ","Gepriesen sei mein erhabener Herr.")) }
            steps.append(Lesson(.straight,prefix+"Wieder aufrichten","سَمِعَ اللَّهُ لِمَنْ حَمِدَهُ. رَبَّنَا وَلَكَ الْحَمْدُ","Allah hört, wer Ihn lobt. Unser Herr, Dir gebührt das Lob."))
            for k in 1...2 {
                steps.append(Lesson(.down,prefix+"Niederwerfung \(k) · Stirn zum Boden","اللَّهُ أَكْبَرُ","Allah ist größer."))
            for rep in 1...3 { steps.append(Lesson(.down,prefix+"Sudschūd · \(rep) von 3","سُبْحَانَ رَبِّيَ الْأَعْلَى","Gepriesen sei mein höchster Herr.")) }
                if k == 1 { steps.append(Lesson(.sit,prefix+"Kurz aufrecht sitzen","اللَّهُ أَكْبَرُ. رَبِّ اغْفِرْ لِي","Allah ist größer. Mein Herr, vergib mir.")) }
            }
            if unit == 2 || unit == n {
                steps.append(Lesson(.sit,prefix+"Hinsetzen · Taschahhud","اللَّهُ أَكْبَرُ. التَّحِيَّاتُ لِلَّهِ وَالصَّلَوَاتُ وَالطَّيِّبَاتُ. السَّلَامُ عَلَيْكَ أَيُّهَا النَّبِيُّ وَرَحْمَةُ اللَّهِ وَبَرَكَاتُهُ. السَّلَامُ عَلَيْنَا وَعَلَى عِبَادِ اللَّهِ الصَّالِحِينَ. أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ","Allah ist größer. Alle Ehrungen, Gebete und guten Dinge gebühren Allah. Friede sei mit dir, Prophet, und Allahs Barmherzigkeit und Segen. Friede sei mit uns und Allahs rechtschaffenen Dienern. Ich bezeuge, dass es keine Gottheit außer Allah gibt und dass Muhammad Sein Diener und Gesandter ist."))
            }
        }
        steps.append(Lesson(.sit,"Segensgebet im Sitzen","اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ. اللَّهُمَّ بَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا بَارَكْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ","O Allah, schenke Muhammad und seiner Familie Gnade und Segen, wie Du Ibrahim und seiner Familie Gnade und Segen geschenkt hast. Du bist des Lobes würdig und erhaben."))
        for side in ["rechts","links"] { steps.append(Lesson(.sit,"Zum Abschluss nach "+side+" grüßen","السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ","Friede sei mit euch und Allahs Barmherzigkeit.")) }
        return steps
    }
}

extension Lesson {
    var recording: (name:String,ext:String)? {
        if let i = Lesson.fatiha.firstIndex(where:{ $0.0 == ar }) { return ("fatiha"+String(i+1),"m4a") }
        if title.contains("Al-Ichlās") { return ("sura112","mp3") }
        return nil
    }
}

@MainActor final class ReaderVoice: ObservableObject {
    let synth = AVSpeechSynthesizer()
    private var recording: AVAudioPlayer?
    var reading: Bool { synth.isSpeaking || recording?.isPlaying == true }
    func arabic(_ step: Lesson) {
        guard let clip = step.recording else { say(step.ar,"ar-SA"); return }
        note = ""
        do {
            guard let url = Bundle.main.url(forResource:clip.name,withExtension:clip.ext) else { throw CocoaError(.fileNoSuchFile) }
            let player = try AVAudioPlayer(contentsOf:url)
            recording = player
            if !player.play() { note = "Audio konnte nicht gestartet werden." }
        } catch { note = "Aufnahme nicht verfügbar. Bitte App-Paket prüfen." }
    }
    @Published var note = ""
    func say(_ text:String,_ lang:String) {
        guard let voice = AVSpeechSynthesisVoice(language:lang), voice.language.hasPrefix(String(lang.prefix(2))) else {
            note = "Passende Systemstimme fehlt. Bitte in iOS installieren."; return
        }
        note = ""
        let speech = AVSpeechUtterance(string:text)
        speech.voice = voice; speech.rate = 0.39
        synth.speak(speech)
    }
    func stop() { recording?.stop(); recording = nil; synth.stopSpeaking(at:.immediate) }
}
struct PrayerGuide: View {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    @State private var temporaryFigure=PrayerProfile.male
    private var displayProfile:PrayerProfile {profile == .neutral ? temporaryFigure:profile}
    @AppStorage("guideHints") var hints = true
    @AppStorage("school") var school = School.unknown.rawValue
    @StateObject private var voice = ReaderVoice()
    @State private var prayer = Prayer.fajr
    @State private var index = 0
    @State private var playing = false
    @State private var yaw = 0.0
    @State private var delay = 5
    @State private var wasDisabled = false
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let steps = Lesson.sequence(prayer)
        let current = steps[min(index,steps.count-1)]
        ScrollViewReader { reader in
            Screen {
                NavigationLink("Gebetswaschung · Wudu in 3D") { Wudu() }.disabled(playing)
                Picker("Gebet",selection:$prayer) { ForEach(Prayer.allCases) { Text($0.rawValue).tag($0) } }.disabled(playing)
                Text("Übungsmodus für das sunnitische Einzelgebet · \(school)").font(.caption)
                if index == 0 {
                    Text("Übe vor dem Gebet. Ob du im Gebet vom Handy lesen darfst, kläre mit deiner Moschee. Al-Fātiha und Al-Ichlās hörst du als Aufnahme. Andere Texte liest eine Systemstimme. Die Übungen zeigen einen allgemeinen Ablauf.").font(.subheadline)
                    if hints { Text("Bereite dich mit der Gebetswaschung vor. Wähle einen sauberen Ort, richte dich zur Qibla aus und fasse die Absicht im Herzen. Stell das Handy gut sichtbar auf.").font(.subheadline) }
                }
                Panel {
                    Text("Schritt \(index+1) von \(steps.count)").font(.caption).id("step")
                    ProgressView(value:Double(index+1),total:Double(steps.count))
                    Text(current.title).font(.title3.bold())
                    if profile == .neutral {
                        Picker("Übungsfigur",selection:$temporaryFigure){
                            Text("Mann").tag(PrayerProfile.male)
                            Text("Frau").tag(PrayerProfile.female)
                        }.pickerStyle(.segmented).disabled(playing)
                    }
                    PrayerModel(pose:current.pose,yaw:yaw,profile:displayProfile).id(displayProfile).frame(height:294)
                        .accessibilityLabel("3D-Modell · " + current.title)
                    HStack {
                        Image(systemName:"rotate.3d")
                        Slider(value:$yaw,in:-180...180).accessibilityLabel("Ansicht drehen")
                        Button("Zurücksetzen") { yaw = 0 }
                    }
                    HStack {
                        Button("Vorne") {yaw = -70}
                        Spacer()
                        Button("Seite") {yaw = 20}
                        Spacer()
                        Button("Hinten") {yaw = 110}
                    }
                    Text(current.ar).font(.title).frame(maxWidth:.infinity,alignment:.trailing).environment(\.layoutDirection,.rightToLeft)
                    Text(current.de).font(.title3)
                    Text("Sinngemäße Bedeutung").font(.caption)
                }
                Button(current.recording == nil ? "Arabisch vorlesen" : "Rezitation hören") { pause(); voice.arabic(current) }
                if current.recording != nil { Text("Rezitation · Aaqib Azeez · CC0").font(.caption) }
                Button("Audio stoppen") { pause() }
                Button("Deutsche Bedeutung hören") { pause(); voice.say(current.de,"de-DE") }
                if !voice.note.isEmpty { Text(voice.note) }
                Stepper("Nachsprechen · \(delay) Sekunden Pause",value:$delay,in:2...20)
                Toggle("Hinweise für Einsteiger",isOn:$hints)
                Link("Al-Fātiha nachlesen und anhören",destination:URL(string:"https://quran.com/1")!)
                Link("Gebetsablauf · Islamic Relief",destination:URL(string:"https://www.islamic-relief.org.uk/resources/knowledge-base/five-pillars-of-islam/salah/how-to-pray-salah/")!)
            }
            .safeAreaInset(edge:.bottom) {
                HStack {
                    Button("Zurück") { pause(); index = max(0,index-1) }.disabled(index == 0)
                    Spacer()
                    Button(playing ? "Pause":"Mitsprechen") { if playing { pause() } else { voice.stop(); playing = true; reader.scrollTo("step",anchor:.top) } }.bold()
                    Spacer()
                    Button(index == steps.count-1 ? "Anfang":"Weiter") { pause(); index = (index+1)%steps.count }
                }.padding().modifier(GlassLink()).padding(.horizontal)
            }
            .onChange(of:index) { _,_ in reader.scrollTo("step",anchor:.top) }
            .onChange(of:prayer) { _,_ in pause(); index = 0 }
            .task(id:playing) {
                guard playing else { return }
                do {
                    while playing && !Task.isCancelled {
                        let step = Lesson.sequence(prayer)[index]
                        voice.say(step.title,"de-DE")
                        try await Task.sleep(for:.milliseconds(350))
                        while voice.synth.isSpeaking { try await Task.sleep(for:.milliseconds(120)) }
                        try Task.checkCancellation()
                        guard playing else { return }
                        voice.arabic(step)
                        if !voice.note.isEmpty { pause(); return }
                        try await Task.sleep(for:.milliseconds(450))
                        while voice.reading { try await Task.sleep(for:.milliseconds(120)) }
                        try await Task.sleep(for:.seconds(delay))
                        guard playing, !Task.isCancelled, index+1 < Lesson.sequence(prayer).count else { playing = false; return }
                        withAnimation(Motion.animation(reduced:reduced)) { index += 1 }
                    }
                } catch { return }
            }
        }.navigationTitle("Beten lernen").navigationBarTitleDisplayMode(.inline)
        .onAppear { wasDisabled = UIApplication.shared.isIdleTimerDisabled }
        .onChange(of:playing) { _,v in UIApplication.shared.isIdleTimerDisabled = v || wasDisabled }
        .onChange(of:phase) { _,v in if v != .active { pause() } }
        .onDisappear { pause(); UIApplication.shared.isIdleTimerDisabled = wasDisabled }
    }
    func pause() { playing = false; voice.stop() }
}
