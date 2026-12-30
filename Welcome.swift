import SwiftUI

enum FocusArea: String, CaseIterable {
    case translate = "Khutbas verstehen", track = "Gebete erfassen", times = "Gebetszeiten & Gebetsruf", learn = "Beten lernen", all = "Alles entdecken"
}
enum School: String, CaseIterable {
    case unknown = "Noch offen", hanafi = "Hanafitisch", maliki = "Malikitisch", shafii = "Schafiitisch", hanbali = "Hanbalitisch", other = "Andere / keine Angabe"
    var asr: Bool? {
        switch self {
        case .unknown, .other: return nil
        case .hanafi: return true
        default: return false
        }
    }
}
struct SchoolInfo: View {
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Was ist eine Rechtsschule?").font(.headline)
            Text("Eine Rechtsschule, auch Madhhab genannt, ist eine Tradition, in der Gelehrte praktische Fragen anhand islamischer Quellen beantworten. Deshalb können sich etwa Gebetshaltungen und die Asr-Zeit unterscheiden.")
            Text("Vier verbreitete sunnitische Schulen").bold()
            Text("Hanafitisch · Türkei, Zentral- und Südasien\nMalikitisch · Nord- und Westafrika\nSchafiitisch · Südostasien und Teile Ostafrikas\nHanbalitisch · besonders Saudi-Arabien")
            Text("Das sind regionale Schwerpunkte. Daneben gibt es weitere Traditionen, etwa die dschafaritische. Deine Herkunft legt deine Praxis nicht fest.")
            Text("Beispiel Türkei: In der 2023 veröffentlichten TFRS-Studie bezeichneten sich 62 von 100 Befragten als hanafitisch. Rund 25 von 100 nannten keine Schule oder machten keine Angabe. Vergleichbare weltweite Zählungen liegen uns nicht vor.")
            Link("Studie ansehen · Abbildung 7",destination:URL(string:"https://iiit.org/wp-content/uploads/2023/12/Faith-and-Religiosity-in-T%C3%BCrkiye-2023.pdf#page=40")!)
            Text("Du kannst die Auswahl offenlassen. Frag in deiner Moschee einfach „Nach welcher Rechtsschule unterrichtet ihr das Gebet und welchen Kalender nutzt ihr für Asr?“").bold()
        }.font(.subheadline)
    }
}
struct Welcome: View {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    @EnvironmentObject var state: AppState
    @EnvironmentObject var live: LiveSession
    @AppStorage("setupComplete") var complete = false
    @AppStorage("defaultLanguage") var preferred = ""
    @AppStorage("focusArea") var savedFocus = FocusArea.all.rawValue
    @AppStorage("school") var savedSchool = School.unknown.rawValue
    @AppStorage("guideHints") var hints = true
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var page = 0
    @State private var beginner: Int?
    @State private var knows: Bool?
    @State private var focus: FocusArea?
    @State private var school = School.unknown
    @State private var language = SourceLanguage.turkish
    @State private var target = 3
    @State private var initialized = false
    var route: [Int] {
        var r = [0,1]
        if focus != .translate {
            if beginner == 0 || beginner == 1 { r.append(2) }
            r.append(3)
        }
        if focus == .translate || focus == .all || focus == .track { r.append(4) }
        return r
    }
    var body: some View {
        ScrollViewReader { reader in
            Screen {
                Text(profile.greeting).font(.largeTitle.bold()).foregroundStyle(Theme.accent).id("top")
                Text("Schritt \(page+1)").font(.subheadline)
                Panel { question }.id(page).transition(Motion.reveal(reduced:reduced))
                GoldButton(title:page == route.count-1 ? "Los geht’s" : "Weiter",icon:"arrow.right") {
                    if page+1 < route.count { move(1) } else { finish() }
                }.disabled((page == 0 && beginner == nil) || (page == 1 && focus == nil) || (route[page] == 2 && knows == nil))
                if page > 0 { Button("Zurück") { move(-1) } }
                Button("Einrichtung überspringen") { complete = true }
                Text("Alle Angaben sind freiwillig. Deine Auswahl bleibt lokal. Beim Übersetzen wird die Quellsprache übertragen.").font(.caption)
                if let e = state.storageError { Text(e) }
            }.onChange(of:page) { _,_ in reader.scrollTo("top",anchor:.top) }
        }.tint(Theme.accent).onAppear {
            guard !initialized else { return }
            initialized = true
            language = SourceLanguage(rawValue:preferred) ?? live.language
            target = state.data.preferences.goal
            school = School(rawValue:savedSchool) ?? .unknown
            focus = FocusArea(rawValue:savedFocus)
        }
    }
    func move(_ step:Int) { withAnimation(Motion.animation(reduced:reduced)) { page += step } }
    func choice(_ label:String,_ selected:Bool,_ action:@escaping ()->Void) -> some View {
        Button { action(); Haptics.selection() } label: {
            HStack { Text(label).multilineTextAlignment(.leading); Spacer(); Image(systemName:selected ? "checkmark.circle.fill":"circle") }
                .padding(12).frame(minHeight:48).background(Theme.accent.opacity(selected ? 0.16 : 0.04),in:RoundedRectangle(cornerRadius:14))
        }.buttonStyle(TactileButtonStyle()).accessibilityValue(selected ? "Ausgewählt":"")
    }
    @ViewBuilder var question: some View {
        switch route[page] {
        case 0:
            SectionHeading(title:"Bist du neu im Islam? Wie vertraut bist du mit den Grundlagen?")
            let labels = ["Ich bin neu im Islam","Ich lerne noch die Grundlagen","Ich kenne mich gut aus","Möchte ich offenlassen"]
            ForEach(labels.indices,id:\.self) { i in choice(labels[i], beginner == i) { beginner = i } }
        case 1:
            SectionHeading(title:"Was ist dein wichtigstes Ziel?")
            ForEach(FocusArea.allCases,id:\.self) { item in choice(item.rawValue,focus == item) { focus = item } }
            Text("Das entscheidet, was du zuerst siehst. Alle Funktionen bleiben verfügbar.").font(.caption)
        case 2:
            SectionHeading(title:"Weißt du, was eine Rechtsschule ist?")
            choice("Ja",knows == true) { knows = true }
            choice("Nein, bitte kurz erklären",knows == false) { knows = false }
            if knows == false { SchoolInfo() }
        case 3:
            SectionHeading(title:"Welcher Rechtsschule folgst du?")
            ForEach(School.allCases,id:\.self) { item in choice(item.rawValue,school == item) { school = item } }
            Text("Die Auswahl schlägt eine Asr-Berechnung vor. Bei offener Auswahl bleibt deine Einstellung erhalten. Der Übungsguide zeigt einen sunnitischen Grundablauf.").font(.caption)
            DisclosureGroup("Einfach erklärt") { SchoolInfo() }
        default:
            if focus != .track {
                SectionHeading(title:"Welche Sprache hörst du am häufigsten?")
                Picker("Sprache",selection:$language) { ForEach(SourceLanguage.allCases) { Text($0.rawValue).tag($0) } }
            }
            if focus != .translate {
                SectionHeading(title:"Was ist dein tägliches Einstiegsziel?")
                Stepper("\(target) von 5 Gebeten", value:$target,in:1...5)
            }
        }
    }
    func finish() {
        let selection = focus ?? .all
        state.preference { p in
            if selection != .translate, let value = school.asr { p.hanafi = value }
            p.goal = target
        }
        guard state.storageError == nil else { return }
        if selection != .translate { savedSchool = school.rawValue }
        if beginner != 3 { hints = beginner != 2 }
        preferred = language.rawValue
        live.language = language
        savedFocus = selection.rawValue
        complete = true
        Haptics.success()
    }
}
struct Verse: Identifiable {
    let id: String
    let arabic: String
    let meaning: String
    static let all = [
        Verse(id:"94/5", arabic:"فَإِنَّ مَعَ الْعُسْرِ يُسْرًا", meaning:"Mit der Schwierigkeit kommt Erleichterung."),
        Verse(id:"2/153", arabic:"يَا أَيُّهَا الَّذِينَ آمَنُوا اسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ إِنَّ اللَّهَ مَعَ الصَّابِرِينَ", meaning:"Ihr Glaubenden, sucht Hilfe in Geduld und Gebet. Allah ist mit den Geduldigen."),
        Verse(id:"93/9", arabic:"فَأَمَّا الْيَتِيمَ فَلَا تَقْهَرْ", meaning:"Behandle das Waisenkind nicht mit Härte."),
        Verse(id:"17/53", arabic:"وَقُل لِّعِبَادِي يَقُولُوا الَّتِي هِيَ أَحْسَنُ", meaning:"Sag meinen Dienern, sie sollen die besten Worte wählen."),
        Verse(id:"14/7", arabic:"لَئِن شَكَرْتُمْ لَأَزِيدَنَّكُمْ", meaning:"Wenn ihr dankbar seid, werde ich euch mehr geben."),
        Verse(id:"49/12", arabic:"وَلَا تَجَسَّسُوا وَلَا يَغْتَب بَّعْضُكُم بَعْضًا", meaning:"Spioniert einander nicht nach und redet nicht schlecht übereinander.")
    ]
    var label: String { "Koran " + id.replacingOccurrences(of:"/",with:":") }
    static func normalize(_ text: String) -> String {
        text.replacingOccurrences(of:"[أإآٱ]", with:"ا", options:.regularExpression)
            .replacingOccurrences(of:"[ً-ْٰـ]", with:"", options:.regularExpression)
            .replacingOccurrences(of:"[^ء-ي]+", with:" ", options:.regularExpression)
            .trimmingCharacters(in:.whitespaces)
    }
    func matches(_ text: String) -> Bool {
        (" " + Self.normalize(text) + " ").contains(" " + Self.normalize(arabic) + " ")
    }
}
struct VerseCard: View {
    @AppStorage("showArabic") var arabic = true
    @State private var offset = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let day = Calendar.current.ordinality(of:.day, in:.year, for:Date()) ?? 1
        let verse = Verse.all[(day + offset) % Verse.all.count]
        Panel {
            Label("Koranimpuls",systemImage:"sparkles").foregroundStyle(Theme.accent)
            if arabic { Text(verse.arabic).font(.title2).frame(maxWidth:.infinity,alignment:.trailing) }
            Text(verse.meaning).font(.headline).id(verse.id).transition(.opacity)
            Text("Sinngemäß · teils Auszüge").font(.caption).foregroundStyle(Theme.muted)
            HStack {
                Link(verse.label, destination:URL(string:"https://quran.com/"+verse.id)!)
                Spacer()
                Button("Weiter") { withAnimation(Motion.animation(reduced:reduced)) { offset += 1 } }
            }
        }
    }
}
