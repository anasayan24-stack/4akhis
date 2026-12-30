import SwiftUI

enum PrayerProfile:String, CaseIterable {
    case pending, male, female, neutral
    static let key="prayerProfile"
    var greeting:String {
        switch self {
        case .male: return "Salam Akhi"
        case .female: return "Salam Ukhti"
        case .neutral,.pending: return "Salam"
        }
    }
    var name:String {
        switch self {
        case .male:return "Männlich"
        case .female:return "Weiblich"
        case .neutral,.pending:return "Keine Angabe"
        }
    }
    var figureName:String {self == .female ? "PrayerSister":"PrayerFigure"}
}

struct FirstProfileView:View {
    @AppStorage(PrayerProfile.key) private var saved=PrayerProfile.pending
    @State private var draft=PrayerProfile.pending
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        Screen {
            Text(draft.greeting).font(.largeTitle.bold()).foregroundStyle(Theme.accent)
                .animation(Motion.animation(reduced:reduced),value:draft)
            Text("Bist du männlich oder weiblich?").font(.title2.bold())
            Text("Deine Wahl bestimmt die Begrüßung und die Figur, die dir das Gebet zeigt.").foregroundStyle(Theme.muted)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12),count:type.isAccessibilitySize ? 1:2),spacing:12){
                option(.male)
                option(.female)
            }
            GoldButton(title:"Weiter",icon:"arrow.right") {saved=draft;Haptics.soft()}
                .disabled(draft == .pending).opacity(draft == .pending ? 0.52:1)
            Button("Ohne Angabe fortfahren") {saved = .neutral}
                .frame(maxWidth:.infinity,minHeight:44)
            Text("Die Angabe ist freiwillig und bleibt auf deinem Gerät. Unter „Mehr“ kannst du sie jederzeit ändern.").font(.footnote).foregroundStyle(Theme.muted)
        }.tint(Theme.accent)
    }
    private func option(_ value:PrayerProfile)->some View {
        Button {
            draft=value
            Haptics.selection()
        } label:{
            VStack(spacing:8) {
                PrayerModel(pose:.stand,yaw:-28,profile:value)
                    .frame(height:type.isAccessibilitySize ? 150:190)
                    .allowsHitTesting(false).accessibilityHidden(true)
                Image(systemName:draft == value ? "checkmark.circle.fill":"circle")
                    .foregroundStyle(Theme.accent).font(.title3)
                Text(value.name).font(.headline).foregroundStyle(Theme.foreground)
                    .minimumScaleFactor(0.82)
                Text(value.greeting).font(.subheadline).foregroundStyle(Theme.accent)
            }.padding(.vertical,16).frame(maxWidth:.infinity)
                .background(Theme.surface,in:RoundedRectangle(cornerRadius:22))
                .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(Theme.accent.opacity(draft==value ? 1:0.25),lineWidth:draft==value ? 2:1))
                .contentShape(Rectangle())
        }.buttonStyle(TactileButtonStyle())
        .accessibilityLabel(value.name+", "+value.greeting)
        .accessibilityAddTraits(draft==value ? .isSelected:[])
    }
}

struct ProfileSettings:View {
    @AppStorage(PrayerProfile.key) private var profile=PrayerProfile.pending
    var body:some View {
        Section {
            Picker("Anrede und Figur",selection:$profile) {
                ForEach([PrayerProfile.male,.female,.neutral],id:\.self){p in Text(p.name).tag(p)}
            }.onChange(of:profile){_,_ in Haptics.selection()}
        } header:{ Text("Persönliche Ansprache") } footer:{
            Text(profile == .neutral ? "Begrüßung „Salam“. Die Figur wählst du im Gebetsguide." : "Deine Begrüßung lautet „\(profile.greeting)“. Diese Wahl gilt auch für die 3D-Figur.")
        }
    }
}
