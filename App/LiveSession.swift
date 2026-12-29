import Foundation
import AVFoundation
import SwiftUI

enum LiveError: LocalizedError {
    case configuration, permission, audio, server(Int), invalidResponse
    var errorDescription: String? {
        switch self {
        case .configuration: return "Bitte HTTPS-Server und Beta-Zugangscode unter Mehr einrichten."
        case .permission: return "Mikrofonzugriff wurde nicht erlaubt."
        case .audio: return "Mikrofon konnte nicht gestartet werden."
        case .server(let code): return "Übersetzungsdienst nicht verfügbar (HTTP \(code))."
        case .invalidResponse: return "Ungültige Antwort vom Übersetzungsdienst."
        }
    }
}
struct TranslationReply: Decodable { let original: String; let german: String }
struct TranslationClient {
    let endpoint:URL
    let token:String
    init(server:String,token:String) throws {
        guard let u = URL(string:server.trimmingCharacters(in:.whitespacesAndNewlines)),
              u.scheme == "https", u.host != nil, u.user == nil, u.password == nil, u.query == nil, u.fragment == nil, !token.isEmpty else { throw LiveError.configuration }
        endpoint = u.appendingPathComponent("v1/translate")
        self.token = token
    }
    func translate(_ audio:Data, language:SourceLanguage, context:String) async throws -> TranslationReply {
        guard var parts = URLComponents(url:endpoint,resolvingAgainstBaseURL:false) else { throw LiveError.configuration }
        parts.queryItems = [URLQueryItem(name:"language",value:language.code)]
        guard let url = parts.url else { throw LiveError.configuration }
        var req = URLRequest(url:url); req.httpMethod = "POST"; req.timeoutInterval = 75
        req.httpBody = audio
        if !context.isEmpty {
            req.setValue(Data(context.suffix(900).utf8).base64EncodedString(), forHTTPHeaderField:"X-Context")
        }
        req.setValue("audio/wav",forHTTPHeaderField:"Content-Type")
        req.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
        let (data,response) = try await URLSession.shared.data(for:req)
        guard let http = response as? HTTPURLResponse else { throw LiveError.invalidResponse }
        guard http.statusCode == 200 else { throw LiveError.server(http.statusCode) }
        return try JSONDecoder().decode(TranslationReply.self,from:data)
    }
}
// Captures consecutive mono PCM buffers without starting/stopping the microphone between chunks.
// In-memory processing only. No raw sound files are written.
final class PCMChunks {
    private let lock = NSLock()
    private var bytes = Data()
    private var rate: UInt32 = 48000
    private var enabled = false
    private var seconds = 12
    func begin(rate:Double, seconds:Int) { lock.lock(); self.seconds=seconds; defer { lock.unlock() }; self.rate = UInt32(rate.rounded()); bytes.removeAll(); enabled = true }
    func consume(_ buffer:AVAudioPCMBuffer) -> [Data] {
        lock.lock(); defer {lock.unlock()}
        guard enabled, let channel = buffer.floatChannelData?[0] else {return []}
        var pcm = [Int16](); pcm.reserveCapacity(Int(buffer.frameLength))
        for i in 0..<Int(buffer.frameLength) {
            let v = channel[i]
            pcm.append(Int16((max(-1,min(1,v.isFinite ? v : 0))*32767).rounded()).littleEndian)
        }
        pcm.withUnsafeBytes { bytes.append(contentsOf:$0) }
        var chunks:[Data] = []
        let size = Int(rate)*2*seconds
        while bytes.count >= size {
            chunks.append(Self.wav(Data(bytes.prefix(size)), rate:rate))
            bytes.removeFirst(size)
        }
        return chunks
    }
    func end(flush:Bool) -> Data? {
        lock.lock(); defer {lock.unlock()}
        enabled = false
        let result = flush && bytes.count >= Int(rate)/2 ? Self.wav(bytes,rate:rate) : nil
        bytes.removeAll()
        return result
    }
    static func wav(_ pcm:Data,rate:UInt32) -> Data {
        var d = Data()
        func str(_ s:String) {d.append(contentsOf:s.utf8)}
        func n32(_ n:UInt32) { var v=n.littleEndian; withUnsafeBytes(of:&v){d.append(contentsOf:$0)} }
        func n16(_ n:UInt16) { var v=n.littleEndian; withUnsafeBytes(of:&v){d.append(contentsOf:$0)} }
        str("RIFF"); n32(UInt32(pcm.count)+36); str("WAVEfmt "); n32(16); n16(1); n16(1); n32(rate)
        n32(rate*2); n16(2); n16(16); str("data"); n32(UInt32(pcm.count)); d.append(pcm)
        return d
    }
}
@MainActor final class LiveSession:ObservableObject {
    @Published private(set) var segments:[TranscriptSegment] = []
    @Published private(set) var recording=false
    @Published private(set) var processing=false
    @Published private(set) var starting=false
    @Published private(set) var message=""
    @Published private(set) var queued=0
    @Published private(set) var demo=false
    @Published private(set) var saved=false
    @Published var language:SourceLanguage = .arabic
    private var actualLanguage:SourceLanguage = .arabic
    private var started=Date()
    private var engine:AVAudioEngine?
    private let chunks = PCMChunks()
    private var client:TranslationClient?
    private var pending:[(Date,Data)] = []
    private var worker:Task<Void,Never>?
    private var observer:NSObjectProtocol?
    private var generation=UUID()
    private var droppedAt:Date?
    var busy:Bool { recording || processing || starting }
    @Published var route: TranslationRoute = .free
    private var isProbe=false
    private var timer:Task<Void,Never>?
    func identify(_ result:(String,String)) {
        let match = SourceLanguage.allCases.first { $0.code == result.0 }
        if let match { language=match }
        message="Vermutlich " + (match?.rawValue ?? result.0+" (bitte Sprache wählen)") + " " + result.1
    }
    func start(server:String,token:String,probe:Bool=false,duration:Int=60) async {
        guard !busy else {return}
        starting=true; message=""
        defer {starting=false}
        let current = UUID(); generation=current
        do {
            var api:TranslationClient?
            if !probe && route != .free {api = try TranslationClient(server:server,token:token)}
            if probe || route != .cloud {
                message="Sprachmodell wird vorbereitet …"
                try await LocalRecognizer.shared.prepare()
                guard generation == current else {return}
                message=probe ? "8 Sekunden sprechen …" : ""
            }
            let permission = await withCheckedContinuation { (continuation: CheckedContinuation<Bool,Never>) in
                AVAudioApplication.requestRecordPermission { continuation.resume(returning:$0) }
            }
            guard generation == current else { return }
            guard permission else {throw LiveError.permission}
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record,mode:.measurement)
            try session.setActive(true)
            let audioEngine = AVAudioEngine()
            let node = audioEngine.inputNode
            let format = node.outputFormat(forBus:0)
            guard format.sampleRate >= 8000, format.sampleRate <= 96000, format.channelCount > 0, format.commonFormat == .pcmFormatFloat32, !format.isInterleaved else {throw LiveError.audio}
            chunks.begin(rate:format.sampleRate,seconds:probe ? 8 : 12)
            let collector=chunks
            node.installTap(onBus:0,bufferSize:4096,format:format) { [weak self] buffer,_ in
                let packets=collector.consume(buffer)
                if !packets.isEmpty { DispatchQueue.main.async { [weak self] in
                    guard let self, self.recording, self.generation == current else { return }
                    if probe, let first=packets.first {
                        self.stop(flush:true)
                        self.processing=true
                        self.message="Sprache wird erkannt …"
                        self.worker=Task {
                            defer { if self.generation == current {self.processing=false;self.worker=nil} }
                            do {
                                let result=try await LocalRecognizer.shared.identify(LocalSamples.decode(first))
                                if self.generation == current {self.identify(result)}
                            } catch { if self.generation == current {self.message=error.localizedDescription} }
                        }
                    } else {for p in packets {self.enqueue(p)}}
                } }
            }
            engine=audioEngine
            audioEngine.prepare()
            try audioEngine.start()
            isProbe=probe
            timer=Task {
                do {try await Task.sleep(for:.seconds(probe ? 12 : duration))} catch {return}
                if generation == current {stop(flush:!probe)}
            }
            actualLanguage=language; client=api; started=Date(); segments=[]; saved=false; demo=false; droppedAt=nil
            recording=true
            observer=NotificationCenter.default.addObserver(forName:AVAudioSession.interruptionNotification,object:nil,queue:.main) { [weak self] _ in
                Task { @MainActor in
                    self?.stop(flush:false)
                    self?.message="Audio wurde unterbrochen. Starte die Übersetzung erneut."
                }
            }
        } catch { stop(flush:false); message=error.localizedDescription }
    }
    private func enqueue(_ data:Data) {
        guard !isProbe else { return }
        if pending.count >= 5 || droppedAt != nil {
            if droppedAt == nil { droppedAt=Date() }
            message="Verbindung zu langsam. Ein Abschnitt fehlt; die Aufnahme läuft weiter."
            return
        }
        pending.append((Date(),data)); queued=pending.count
        runWorker()
    }
    private func runWorker() {
        guard worker == nil else {return}
        let client=self.client, mode=route
        let active = generation, source=actualLanguage
        processing=true
        worker=Task {
            while !pending.isEmpty && !Task.isCancelled && generation == active {
                let (timestamp,audio)=pending.removeFirst(); queued=pending.count
                do {
                    let context = segments.suffix(2).reversed().prefix(while: { !$0.isGap }).reversed().map(\.original).joined(separator:" ")
                    let reply:TranslationReply
                    if mode == .cloud,let client {
                        reply=try await client.translate(audio,language:source,context:context)
                    } else {
                        let text=try await LocalRecognizer.shared.recognize(LocalSamples.decode(audio),code:source.code)
                        try Task.checkCancellation()
                        if text.isEmpty {continue}
                        reply=try await TextService.translate(text,language:source,context:context,client:client)
                    }
                    guard !Task.isCancelled, generation == active else {return}
                    if !reply.german.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
                        segments.append(TranscriptSegment(original:reply.original,german:reply.german,timestamp:timestamp))
                    }
                } catch {
                    guard !Task.isCancelled, generation == active else {return}
                    segments.append(TranscriptSegment(original:"",german:"[Abschnitt konnte nicht übersetzt werden.]",timestamp:timestamp,isGap:true))
                    message=error.localizedDescription
                }
            }
            guard generation == active else {return}
            if let gap=droppedAt {
                segments.append(TranscriptSegment(original:"",german:"[Ein oder mehrere Audioabschnitte fehlen.]",timestamp:gap,isGap:true))
                droppedAt=nil
            }
            processing=false; worker=nil
        }
    }
    func stop(flush:Bool=true) {
        timer?.cancel();timer=nil
        let wasRecording=recording
        recording=false
        if let engine { engine.inputNode.removeTap(onBus:0); engine.stop() }
        engine=nil
        let final=chunks.end(flush:flush)
        if let observer {NotificationCenter.default.removeObserver(observer)}; observer=nil
        if wasRecording || starting { try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation); try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        if flush, let final { enqueue(final) }
        if !flush {
            generation=UUID(); worker?.cancel(); worker=nil
            if !isProbe && (!pending.isEmpty || processing || wasRecording) {
                segments.append(TranscriptSegment(original:"",german:"[Aufnahme wurde beendet; letzter Abschnitt möglicherweise unvollständig.]",timestamp:Date(),isGap:true))
            }
            pending=[]; droppedAt=nil; queued=0; processing=false
        }
    }
    func example() {
        guard !busy else {return}
        demo=true; saved=false; started=Date(); actualLanguage=language
        segments=[TranscriptSegment(original:"",german:"Geduld bedeutet, auch in schwierigen Momenten freundlich und ruhig zu bleiben.",timestamp:Date()),TranscriptSegment(original:"",german:"Gute Gewohnheiten entstehen durch kleine, beständige Schritte.",timestamp:Date())]
        message="Beispieltext – keine echte Aufnahme."
    }
    func markSaved(_ success:Bool) {
        if success { saved=true } else { message="Die Übersetzung konnte nicht gespeichert werden. Bitte sichere den Text manuell." }
    }
    func sermon(title:String) -> Sermon? {
        guard !busy, !saved, !demo, segments.contains(where:{!$0.isGap}) else {return nil}
        return Sermon(title:title.isEmpty ? "Khutba – "+started.formatted(date:.abbreviated,time:.omitted):title,date:started,language:actualLanguage,segments:segments)
    }
}
