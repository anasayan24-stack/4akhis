import SwiftUI

struct RamadanSettings: Codable {
    var shift = 0
    var length: Int? = nil
}
struct RamadanBook: Codable {
    var settings: [Int:RamadanSettings] = [:]
    var fasts: Set<String> = []
}
struct RamadanMonth {
    let year:Int
    let dates:[Date]
    let baseCount:Int
    let leading:Int

    init(year:Int, settings:RamadanSettings, calendar:Calendar) {
        self.year=year
        var h=Calendar(identifier:.islamicUmmAlQura)
        h.timeZone=calendar.timeZone
        guard let date=h.date(from:DateComponents(year:year,month:9,day:1,hour:12)),
              let range=h.range(of:.day,in:.month,for:date),
              let first=calendar.date(byAdding:.day,value:settings.shift,to:date) else {
            dates=[]; baseCount=0; leading=0; return
        }
        baseCount=range.count
        leading=(calendar.component(.weekday,from:first)+5)%7
        let n=settings.length ?? range.count
        dates=(0..<n).compactMap{calendar.date(byAdding:.day,value:$0,to:first)}
    }
    static func relevantYear(_ now:Date,_ calendar:Calendar,_ book:RamadanBook) -> Int {
        var h=Calendar(identifier:.islamicUmmAlQura)
        h.timeZone=calendar.timeZone
        let y=h.component(.year,from:now)
        let m=Self(year:y,settings:book.settings[y] ?? RamadanSettings(),calendar:calendar)
        guard let last=m.dates.last else {return y}
        return calendar.compare(now,to:last,toGranularity:.day) == .orderedDescending ? y+1 : y
    }
}

struct RamadanView:View {
    @EnvironmentObject private var state:AppState
    @Environment(\.dynamicTypeSize) private var type
    @State private var chosenYear:Int?
    @State private var chosenIndex:Int?
    private var book:RamadanBook {state.data.ramadan ?? RamadanBook()}
    private var cal:Calendar {state.calendar}
    private var current:Int {RamadanMonth.relevantYear(state.now,cal,book)}
    private var year:Int {chosenYear ?? current}
    private var settings:RamadanSettings {book.settings[year] ?? RamadanSettings()}
    private func key(_ d:Date)->String {DayKey.make(d,calendar:cal)}
    private func text(_ d:Date,_ format:String)->String {
        let f=DateFormatter()
        f.locale=Locale(identifier:"de_DE"); f.calendar=cal; f.timeZone=cal.timeZone
        f.dateFormat=format;return f.string(from:d)
    }
    private func apply(_ value:RamadanSettings){
        let editing=year
        chosenYear=editing
        var b=book; b.settings[editing]=value
        state.updateRamadan(b);chosenIndex=nil
    }
    private func changeYear(_ delta:Int){
        chosenYear=year+delta;chosenIndex=nil;Haptics.selection()
    }
    var body:some View {
        let month=RamadanMonth(year:year,settings:settings,calendar:cal)
        let today=month.dates.firstIndex {cal.isDate($0,inSameDayAs:state.now)}
        let i=min(chosenIndex ?? today ?? 0,max(0,month.dates.count-1))
        let count=month.dates.filter{book.fasts.contains(key($0))}.count
        Screen {
            if let first=month.dates.first, let last=month.dates.last {
                Panel {
                    HStack {
                        Button {changeYear(-1)} label:{Image(systemName:"chevron.left").frame(width:44,height:44)}
                            .accessibilityLabel("Vorheriger Ramadan").disabled(year<=current-5)
                        Spacer()
                        Text("Ramadan "+String(year)).font(.title2.bold()).foregroundStyle(Theme.accent)
                        Spacer()
                        Button {changeYear(1)} label:{Image(systemName:"chevron.right").frame(width:44,height:44)}
                            .accessibilityLabel("Nächster Ramadan").disabled(year>=current+5)
                    }
                    Text(text(first,"d. MMM yyyy")+" – "+text(last,"d. MMM yyyy")).font(.subheadline)
                    if let today {
                        Button("Heute · Tag \(today+1)") {chosenIndex=today}
                    } else if first>state.now {
                        let n=cal.dateComponents([.day],from:cal.startOfDay(for:state.now),to:cal.startOfDay(for:first)).day ?? 0
                        Text(n==1 ? "Morgen ist der erste Fastentag." : "Noch \(n) Tage bis zum ersten Fastentag.")
                    }
                    ProgressView(value:Double(count),total:Double(month.dates.count)).tint(Theme.accent)
                    Text("\(count) von \(month.dates.count) Tagen als gefastet markiert").font(.subheadline)
                    if year != current {Button("Zum aktuellen oder nächsten Ramadan"){chosenYear=nil;chosenIndex=nil}}
                }
                daily(month.dates[i],number:i+1)
                calendarGrid(month,i)
                adjust(month)
            } else {Text("Kalenderdaten sind derzeit nicht verfügbar.")}
        }.navigationTitle("Fastenkalender").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder private func daily(_ date:Date,number:Int)->some View {
        let schedule=state.schedule(date)
        let id=key(date)
        let done=book.fasts.contains(id)
        let future=cal.compare(date,to:state.now,toGranularity:.day) == .orderedDescending
        Panel {
            Text("Tag \(number) · "+text(date,"EEE, d. MMMM")).font(.headline)
            if let dawn=schedule.first(where:{$0.prayer == .fajr})?.time,
               let evening=schedule.first(where:{$0.prayer == .maghrib})?.time,evening>dawn {
                let minutes=Int((evening.timeIntervalSince(dawn)/60).rounded())
                ViewThatFits(in:.horizontal) {
                    HStack {clock("Suhur bis Fajr",dawn);Spacer();clock("Iftar · Maghrib",evening)}
                    VStack(alignment:.leading,spacing:10){clock("Suhur bis Fajr",dawn);clock("Iftar · Maghrib",evening)}
                }
                Text("\(minutes/60) Std. \(minutes%60) Min. · "+(state.data.preferences.manualMunich ? state.data.preferences.chosen.name : "GPS-Standort")).font(.caption)
                if cal.isDate(date,inSameDayAs:state.now) {
                    if state.now<evening {
                        let early=state.now<dawn
                        HStack {Text(early ? "Bis Fajr" : "Bis Iftar"); Spacer()
                            Text(timerInterval:state.now...(early ? dawn : evening),countsDown:true).monospacedDigit().multilineTextAlignment(.trailing)
                        }
                    } else {Text("Die Iftar-Zeit ist erreicht.")}
                }
                Text("Berechnete Ortszeiten. Bitte mit deiner Moschee abgleichen.").font(.caption).foregroundStyle(Theme.muted)
            } else {
                Text("Wähle einen Ort für die Fastenzeiten.")
                NavigationLink("Ort auswählen"){ManualLocation()}
                Button("GPS verwenden"){state.requestLocation()}
            }
            Button {
                var b=book
                if done {b.fasts.remove(id)} else {b.fasts.insert(id)}
                state.updateRamadan(b)
                if state.storageError==nil {Haptics.selection()}
            } label:{
                Label(done ? "Gefastet · rückgängig" : "Als gefastet markieren",systemImage:done ? "checkmark.circle.fill":"circle")
                    .frame(maxWidth:.infinity,minHeight:44)
            }.buttonStyle(.bordered).disabled(future || state.storageError != nil)
            if future {Text("Ab diesem Tag kannst du dein Fasten eintragen.").font(.caption)}
        }
    }
    private func clock(_ title:String,_ time:Date)->some View {
        VStack(alignment:.leading){Text(title).font(.subheadline);Text(text(time,"HH:mm")).font(.title.bold()).monospacedDigit().foregroundStyle(Theme.accent)}
    }
    private func calendarGrid(_ m:RamadanMonth,_ selected:Int)->some View {
        let short=["Mo","Di","Mi","Do","Fr","Sa","So"]
        let big=type.isAccessibilitySize
        return VStack(alignment:.leading) {
            Text("Fastentag auswählen").font(.headline)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:big ? 1:7),spacing:5) {
                if !big {
                    ForEach(short,id:\.self){Text($0).font(.caption)}
                    ForEach(0..<m.leading,id:\.self){_ in Color.clear.frame(height:1)}
                }
                ForEach(m.dates.indices,id:\.self){i in
                    let d=m.dates[i]
                    let done=book.fasts.contains(key(d))
                    Button {chosenIndex=i;Haptics.selection()} label:{
                        VStack(spacing:3) {
                            Text(big ? text(d,"EEE, dd.MM.") : "\(cal.component(.day,from:d))").fontWeight(.semibold)
                            if done {Image(systemName:"checkmark").font(.caption2)}
                            else {Text("R\(i+1)").font(.caption2)}
                        }.frame(maxWidth:.infinity,minHeight:49)
                        .foregroundStyle(i==selected ? Theme.onAccent : done ? Theme.accent:Theme.foreground)
                        .background(i==selected ? Theme.accent:Theme.surface,in:RoundedRectangle(cornerRadius:12))
                    }.buttonStyle(.plain)
                    .accessibilityLabel(text(d,"d. MMMM")+", Ramadan \(i+1)"+(done ? ", gefastet":""))
                    .accessibilityAddTraits(i==selected ? .isSelected:[])
                }
            }
            Text("Oben steht das Kalenderdatum, darunter der Ramadan-Tag oder ein Haken für dein Fasten.").font(.caption).foregroundStyle(Theme.muted)
        }
    }
    private func adjust(_ month:RamadanMonth)->some View {
        Panel {
            Text("Grundlage ist der Umm-al-Qura-Kalender. Je nach Mondsichtung kann deine Gemeinde abweichen.").font(.footnote)
            DisclosureGroup("An meine Moschee anpassen") {
                Stepper("Beginn verschieben · \(settings.shift) Tage",value:Binding(get:{settings.shift},set:{v in var s=settings;s.shift=v;apply(s)}),in:-2...2)
                Picker("Monatslänge",selection:Binding(get:{settings.length ?? 0},set:{v in var s=settings;s.length=v==0 ? nil:v;apply(s)})) {
                    Text("Automatisch (\(month.baseCount))").tag(0)
                    Text("29 Tage").tag(29)
                    Text("30 Tage").tag(30)
                }
                Text("Änderungen gelten für dieses Jahr. Einträge bleiben am ursprünglichen Kalenderdatum.").font(.caption)
                Button("Auf Berechnung zurücksetzen"){apply(RamadanSettings())}
            }.disabled(state.storageError != nil)
        }
    }
}
