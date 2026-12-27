import SwiftUI

struct ContentView: View {
    @State private var source = "Arabic"
    @State private var target = "German"
    private let languages = ["Arabic", "Turkish", "German", "English", "Urdu"]
    var body: some View {
        TabView {
            NavigationStack {
                List {
                    Section("Assalamu Alaikum") {
                        Text("Understand every Khutba. Stay connected to your faith.")
                        Label("Live translation — in development", systemImage: "waveform")
                        Label("Prayer times — planned", systemImage: "clock")
                        Label("Lock Screen widgets — planned", systemImage: "iphone")
                    }
                }.navigationTitle("Khutba Connect")
            }.tabItem { Label("Home", systemImage: "house") }
            NavigationStack {
                Form {
                    Picker("Sermon language", selection: $source) { ForEach(languages, id: \.self) { Text($0) } }
                    Picker("Translation language", selection: $target) { ForEach(languages, id: \.self) { Text($0) } }
                    Section("Live transcript") {
                        Text("Live recognition and translation are not connected yet.")
                        Button("Start translation") {}.disabled(true)
                    }
                    Text("Use silently and only with permission to capture audio.").font(.footnote)
                }.navigationTitle("Translate")
            }.tabItem { Label("Translate", systemImage: "captions.bubble") }
            NavigationStack { QiblaView() }.tabItem { Label("Qibla", systemImage: "location.north.line") }
        }.tint(Color(red: 0.13, green: 0.35, blue: 0.28))
    }
}

struct QiblaView: View {
    @State private var latitude = "48.1374"
    @State private var longitude = "11.5755"
    var body: some View {
        Form {
            Section("Coordinates (Munich example)") {
                TextField("Latitude", text: $latitude)
                TextField("Longitude", text: $longitude)
            }
            if let lat = Double(latitude), let lon = Double(longitude), let bearing = Qibla.bearing(latitude: lat, longitude: lon) {
                Section("Direction from true north") { Text(bearing.formatted(.number.precision(.fractionLength(1))) + "°") }
            } else { Text("Enter valid coordinates away from the Kaaba and its antipode.") }
            Text("Manual bearing only. Live compass and location are planned.").font(.footnote)
        }.navigationTitle("Qibla")
    }
}
