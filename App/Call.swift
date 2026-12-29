import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import UserNotifications

enum CallFile {
    static let directory = FileManager.default.urls(for:.libraryDirectory,in:.userDomainMask)[0].appendingPathComponent("Sounds",isDirectory:true)
    static let name = "Adhan.caf"
    static var clip: URL { directory.appendingPathComponent(name) }
    static var available: Bool { FileManager.default.fileExists(atPath:clip.path) }
    static var full: URL? {
        guard let value = UserDefaults.standard.string(forKey:"callFile"), value.hasPrefix("FullAdhan."), !value.contains("/") else { return nil }
        return directory.appendingPathComponent(value)
    }
    static func remove() {
        if let full { try? FileManager.default.removeItem(at:full) }
        try? FileManager.default.removeItem(at:clip)
        UserDefaults.standard.removeObject(forKey:"callFile")
    }
    static func store(_ input:URL) throws {
        let granted = input.startAccessingSecurityScopedResource()
        defer { if granted { input.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        guard (try input.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? Int.max) <= 32000000 else { throw CocoaError(.fileReadTooLarge) }
        let file = try AVAudioFile(forReading:input)
        let format = file.processingFormat
        guard format.channelCount <= 2, format.sampleRate <= 96000, format.sampleRate >= 8000, file.length > 0 else { throw CocoaError(.fileReadCorruptFile) }
        let frames = AVAudioFrameCount(min(file.length,Int64(format.sampleRate*25)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:frames) else { throw CocoaError(.fileReadCorruptFile) }
        try file.read(into:buffer,frameCount:frames)
        guard buffer.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }
        var dir = directory
        try fm.createDirectory(at:dir,withIntermediateDirectories:true)
        var vals = URLResourceValues(); vals.isExcludedFromBackup = true
        try dir.setResourceValues(vals)
        let temp = directory.appendingPathComponent(UUID().uuidString+".caf")
        defer { try? fm.removeItem(at:temp) }
        do {
            let out = try AVAudioFile(forWriting:temp,settings:[AVFormatIDKey:kAudioFormatLinearPCM,AVSampleRateKey:format.sampleRate,AVNumberOfChannelsKey:format.channelCount,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false,AVLinearPCMIsBigEndianKey:false])
            try out.write(from:buffer)
        }
        let short = try Data(contentsOf:temp)
        let original = try Data(contentsOf:input)
        let target = directory.appendingPathComponent("FullAdhan."+input.pathExtension.lowercased())
        let old = full
        try original.write(to:target,options:.atomic)
        try short.write(to:clip,options:.atomic)
        UserDefaults.standard.set(target.lastPathComponent,forKey:"callFile")
        if let old, old != target { try? fm.removeItem(at:old) }
    }
    static func words(fajr:Bool) -> String {
        let big = "اللَّهُ أَكْبَرُ"
        var parts = Array(repeating:big,count:4)
        for phrase in ["أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ","أَشْهَدُ أَنَّ مُحَمَّدًا رَسُولُ اللَّهِ","حَيَّ عَلَى الصَّلَاةِ","حَيَّ عَلَى الْفَلَاحِ"] { parts += [phrase,phrase] }
        if fajr { parts += Array(repeating:"الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ",count:2) }
        return (parts + [big,big,"لَا إِلَهَ إِلَّا اللَّهُ"]).joined(separator:". ")
    }
}
struct CallSettings: View {
    @EnvironmentObject var state: AppState
    @StateObject private var reader = ReaderVoice()
    @State private var player: AVAudioPlayer?
    @State private var importing = false
    @State private var fileReady = CallFile.available
    @State private var busy = false
    @State private var status = ""
    @State private var dawn = false
    @AppStorage("callMode") private var mode = 0
    @AppStorage("callMask") private var mask = 31
    var body: some View {
        Form {
            Section("Gebetszeiten") {
                Toggle("Erinnerungen",isOn:Binding(get:{state.data.preferences.reminders},set:{ value in Task { await state.enableReminders(value) } }))
                if state.coords == nil { Text("Wähle unter Mehr einen Standort für die Gebetszeiten.") }
                if let e = state.notificationError { Text(e) }
                Picker("Ton",selection:$mode) {
                    Text("Lautlos").tag(0)
                    Text("Systemton").tag(1)
                    if fileReady { Text("Adhan · bis 25 Sek.").tag(2) }
                }
                if mode != 0 {
                    ForEach(Prayer.allCases.indices,id:\.self) { i in
                        Toggle(Prayer.allCases[i].rawValue,isOn:Binding(get:{mask & (1 << i) != 0},set:{ value in
                            if value { mask |= 1 << i } else { mask &= ~(1 << i) }
                        }))
                    }
                    Text("Ausgeschaltete Gebete bleiben lautlos. iOS-Fokus und die Toneinstellungen können den Ruf stummschalten.").font(.caption)
                }
            }
            Section("Eigener Gebetsruf") {
                Button(fileReady ? "Aufnahme ersetzen" : "Aufnahme importieren") { stop(); importing = true }.disabled(busy)
                if busy { ProgressView() }
                if fileReady {
                    Button("Vollständigen Adhan hören") {
                        stop()
                        guard let url = CallFile.full else { return }
                        do { player = try AVAudioPlayer(contentsOf:url); player?.play() } catch { status = "Wiedergabe fehlgeschlagen." }
                    }
                    Button("Aufnahme entfernen",role:.destructive) { stop(); CallFile.remove(); fileReady = false; mode = 0; status = ""; state.updateNotifications() }.disabled(busy)
                }
                Text("Nutze eine eigene oder freigegebene Audiodatei bis 32 MB. Bei aktivierten Erinnerungen spielt iOS die ersten maximal 25 Sekunden als Mitteilungston. Die ganze Aufnahme kannst du hier anhören.").font(.caption)
                if !status.isEmpty { Text(status) }
            }
            Section("Wortlaut kennenlernen") {
                Toggle("Fajr-Zusatz",isOn:$dawn)
                Button("Arabisch vorlesen") { stop(); reader.say(CallFile.words(fajr:dawn),"ar-SA") }
                Text("Gesprochene Lernhilfe mit Systemstimme. Kein gesungener Gebetsruf.").font(.caption)
                if !reader.note.isEmpty { Text(reader.note) }
            }
            Button("Wiedergabe stoppen") { stop() }
        }.navigationTitle("Gebetsruf")
        .onChange(of:mode) { _,_ in state.updateNotifications() }
        .onChange(of:mask) { _,_ in state.updateNotifications() }
        .onDisappear { stop() }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.audio]) { result in
            guard case .success(let url) = result else { return }
            busy = true
            Task {
                do {
                    try await Task.detached { try CallFile.store(url) }.value
                    fileReady = true; status = "Importiert. Wähle oben Adhan als Ton."
                    state.updateNotifications()
                } catch { status = "Import fehlgeschlagen. Versuche eine WAV- oder M4A-Datei." }
                busy = false
            }
        }
    }
    func stop() { player?.stop(); reader.stop() }
}
