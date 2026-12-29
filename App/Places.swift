import SwiftUI
struct FixedPlace:Codable {
    let name:String
    let lat:Double
    let lon:Double
    static let cities:[FixedPlace]=[
        FixedPlace(name:"München",lat:48.1372,lon:11.5756),
        FixedPlace(name:"Berlin",lat:52.52,lon:13.405),
        FixedPlace(name:"Hamburg",lat:53.55,lon:9.99),
        FixedPlace(name:"Köln",lat:50.94,lon:6.96),
        FixedPlace(name:"Frankfurt am Main",lat:50.11,lon:8.68),
        FixedPlace(name:"Stuttgart",lat:48.78,lon:9.18),
        FixedPlace(name:"Düsseldorf",lat:51.23,lon:6.78),
        FixedPlace(name:"Dortmund",lat:51.51,lon:7.47),
        FixedPlace(name:"Essen",lat:51.46,lon:7.01),
        FixedPlace(name:"Nürnberg",lat:49.45,lon:11.08),
        FixedPlace(name:"Hannover",lat:52.37,lon:9.73),
        FixedPlace(name:"Bremen",lat:53.08,lon:8.8),
        FixedPlace(name:"Duisburg",lat:51.43,lon:6.76),
        FixedPlace(name:"Leipzig",lat:51.34,lon:12.37),
        FixedPlace(name:"Wien",lat:48.21,lon:16.37),
        FixedPlace(name:"Zürich",lat:47.38,lon:8.54),
    ]
}
struct ManualLocation:View {
    @EnvironmentObject var state:AppState
    @Environment(\.dismiss) var dismiss
    @State private var lat=""
    @State private var lon=""
    private var custom:FixedPlace? {
        guard let a=Double(lat.replacingOccurrences(of:",",with:".")),
              let b=Double(lon.replacingOccurrences(of:",",with:".")),
              (-89.9...89.9).contains(a),(-180.0...180.0).contains(b) else {return nil}
        return FixedPlace(name:"Eigener Ort",lat:a,lon:b)
    }
    func use(_ place:FixedPlace){
        state.preference {$0.fixedPlace=place;$0.manualMunich=true}
        dismiss()
    }
    var body:some View {
        List {
            Section("Fester Ort · Zeitzone Berlin") {
                Text("Für Orte mit mitteleuropäischer Zeit. Der Kompass benötigt GPS. Bei fester Auswahl siehst du die Richtung in Grad.")
                TextField("Breitengrad",text:$lat)
                TextField("Längengrad",text:$lon)
                Button("Koordinaten verwenden"){if let custom {use(custom)}}.disabled(custom==nil)
            }
            ForEach(FixedPlace.cities,id:\.name) {place in Button(place.name){use(place)}}
        }.navigationTitle("Ort auswählen")
    }
}
struct Listening:View {
    @StateObject private var voice=ReaderVoice()
    @State private var player:Task<Void,Never>?
    private let clips=Array(Lesson.sequence(.fajr).filter{$0.recording != nil}.prefix(8))
    func play(_ items:[Lesson]){
        stop()
        player=Task { @MainActor in
            for item in items {
                guard !Task.isCancelled else {return}
                voice.arabic(item)
                while voice.reading {do {try await Task.sleep(for:.milliseconds(100))}catch{return}}
            }
        }
    }
    func stop(){player?.cancel();voice.stop()}
    var body:some View {
        Screen {
            Button("Beide Suren anhören"){play(clips)}
            Text(voice.note)
            ForEach(clips.indices,id:\.self){i in
                Panel {
                    Button(clips[i].title){play([clips[i]])}
                    Text(clips[i].ar).font(.title2)
                    Text(clips[i].de)
                }
            }
        }.navigationTitle("Rezitationen").toolbar{Button("Stopp"){stop()}}.onDisappear{stop()}
    }
}
