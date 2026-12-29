import Foundation
import AVFoundation
import WhisperKit

enum TranslationRoute: String, CaseIterable {
    case free = "MyMemory", economical = "Text-KI", cloud = "Audio-KI"
    var notice: String {
        switch self {
        case .free: return "Whisper erkennt Sprache auf dem iPhone. Der Text geht per URL an MyMemory und kann dort gespeichert werden. Begrenztes Freikontingent. Keine vertraulichen Inhalte verwenden."
        case .economical: return "Whisper erkennt Sprache auf dem iPhone. Nur Text und kurzer Kontext gehen über deinen Server zur kostenpflichtigen OpenAI-API."
        case .cloud: return "Audio und Kontext gehen über deinen Server an OpenAI. Die Verarbeitung kostet zusätzlich zur Textübersetzung."
        }
    }
}
enum SpeechIssue: LocalizedError {
    case quiet, missing, limit, unavailable
    var errorDescription: String? {
        switch self {
        case .quiet: return "Zu leise. Bitte mit klarer Sprache wiederholen."
        case .missing: return "Lokales Modell nicht geladen. Öffne zuerst die Sprachoptionen."
        case .limit: return "MyMemory-Limit erreicht. Versuche es später erneut."
        case .unavailable: return "Keine verlässliche Übersetzung verfügbar."
        }
    }
}
enum LocalSamples {
    static func decode(_ wav: Data) -> [Float] {
        guard wav.count > 45 else { return [] }
        let rate = Int(wav[24]) + Int(wav[25])*256 + Int(wav[26])*65536
        guard (8000...96000).contains(rate) else { return [] }
        let count = (wav.count-44)/2
        var result = [Float]()
        result.reserveCapacity(count*16000/rate)
        for j in 0..<(count*16000/rate) {
            let a = j*rate/16000
            let b = min(count,max(a+1,(j+1)*rate/16000))
            var value: Float = 0
            for k in a..<b {
                let v = UInt16(wav[44+k*2]) | (UInt16(wav[45+k*2]) << 8)
                value += Float(Int16(bitPattern:v))/32768
            }
            result.append(value/Float(b-a))
        }
        return result
    }
    static func dialect(_ text: String) -> String {
        let clean = text.replacingOccurrences(of:"[ً-ْـ]",with:"",options:.regularExpression)
            .replacingOccurrences(of:"[إأآ]",with:"ا",options:.regularExpression)
        let words = Set(clean.components(separatedBy: CharacterSet.letters.inverted))
        let groups = [("Ägyptisch","ازاي دلوقتي النهارده اوي عايز عاوز كده"),("Levantinisch","هلق هلا بدي كتير هيك شو ليش"),("Maghrebinisch","بزاف دابا واش شنو ديال غادي برشا"),("Golfregion","الحين وايد شلون وش ابغى شخباركم")]
        let scores = groups.map { ($0.0,words.intersection($0.1.components(separatedBy:" ")).count) }.sorted { $0.1 > $1.1 }
        return scores[0].1 >= 2 && scores[0].1 > scores[1].1 ? "Worthinweis auf "+scores[0].0+" · unsicher" : "Dialekt unklar"
    }
}
actor LocalRecognizer {
    static let shared = LocalRecognizer()
    private var kit: WhisperKit?
    func prepare() async throws {
        if kit == nil { kit = try await WhisperKit(model:"openai_whisper-tiny",verbose:false,load:true) }
    }
    func recognize(_ samples:[Float], code:String?) async throws -> String {
        guard let kit else { throw SpeechIssue.missing }
        guard !samples.isEmpty, samples.contains(where:{abs($0)>0.008}) else { return "" }
        let hint = code == "prs" ? "fa" : (["so","kmr"].contains(code ?? "") ? nil : code)
        let opts = DecodingOptions(language:hint,temperatureFallbackCount:1,detectLanguage:hint == nil,skipSpecialTokens:true,withoutTimestamps:true)
        let results: [TranscriptionResult] = try await kit.transcribe(audioArray:samples,decodeOptions:opts)
        return results.map(\.text).joined(separator:" ").trimmingCharacters(in:.whitespacesAndNewlines)
    }
    func identify(_ samples:[Float]) async throws -> (String,String) {
        guard let kit else { throw SpeechIssue.missing }
        guard samples.count >= 16000, samples.reduce(Float(0),{$0+$1*$1})/Float(samples.count)>0.000004 else {throw SpeechIssue.quiet}
        // WhisperKit 0.15.0 spells its array overload "detectLangauge".
        let result = try await kit.detectLangauge(audioArray:samples)
        let code = result.language.lowercased()
        let transcript = code == "ar" ? (try? await recognize(samples,code:"ar")) ?? "" : ""
        return (code, code == "ar" ? LocalSamples.dialect(transcript) : "")
    }
    func sample() async throws -> (String,String) {
        guard let url = Bundle.main.url(forResource:"sura112",withExtension:"mp3") else {throw LiveError.audio}
        let file = try AVAudioFile(forReading:url)
        let rate = file.processingFormat.sampleRate
        let capacity = AVAudioFrameCount(rate*8)
        guard let buffer = AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:capacity) else {throw LiveError.audio}
        try file.read(into:buffer,frameCount:capacity)
        guard let channel = buffer.floatChannelData?[0] else {throw LiveError.audio}
        let count = Int(Double(buffer.frameLength)*16000/rate)
        return try await identify((0..<count).map {channel[Int(Double($0)*rate/16000)]})
    }
}
enum TextService {
    static func split(_ text:String) -> [String] {
        var pieces:[String] = [], chunk=""
        for word in text.split(whereSeparator:{$0.isWhitespace}) {
            if chunk.utf8.count+word.utf8.count+1>480 && !chunk.isEmpty { pieces.append(chunk); chunk="" }
            if !chunk.isEmpty { chunk+=" " }
            for scalar in word.unicodeScalars {
                if chunk.utf8.count+String(scalar).utf8.count>480 { pieces.append(chunk);chunk="" }
                chunk.unicodeScalars.append(scalar)
            }
        }
        if !chunk.isEmpty {pieces.append(chunk)}
        return pieces
    }
    static func translate(_ text:String,language:SourceLanguage,context:String,client:TranslationClient?) async throws -> TranslationReply {
        if let client {
            let url = client.endpoint.deletingLastPathComponent().appendingPathComponent("text")
            var req = URLRequest(url:url)
            req.httpMethod="POST"
            req.setValue("Bearer "+client.token,forHTTPHeaderField:"Authorization")
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
            req.httpBody=try JSONEncoder().encode(["text":text,"language":language.code,"context":String(context.suffix(900))])
            let (data,res)=try await URLSession.shared.data(for:req)
            guard let http=res as? HTTPURLResponse else {throw LiveError.invalidResponse}
            guard http.statusCode == 200 else {throw LiveError.server(http.statusCode)}
            return try JSONDecoder().decode(TranslationReply.self,from:data)
        }
        var result:[String]=[]
        for piece in split(text) {
            try Task.checkCancellation()
            var parts=URLComponents(string:"https://api.mymemory.translated.net/get")!
            parts.queryItems=[URLQueryItem(name:"q",value:piece),URLQueryItem(name:"langpair",value:language.code+"|de")]
            guard let url=parts.url else {throw LiveError.configuration}
            let session=URLSession(configuration:.ephemeral)
            defer { session.finishTasksAndInvalidate() }
            let (data,response)=try await session.data(from:url)
            guard let http=response as? HTTPURLResponse else {throw LiveError.invalidResponse}
            if http.statusCode == 429 {throw SpeechIssue.limit}
            let obj=try JSONSerialization.jsonObject(with:data) as? [String:Any]
            if obj?["quotaFinished"] as? Bool == true {throw SpeechIssue.limit}
            guard http.statusCode == 200, String(describing:obj?["responseStatus"] ?? "") == "200",
                  let payload=obj?["responseData"] as? [String:Any],let translated=payload["translatedText"] as? String,
                  !translated.isEmpty,translated != piece else {throw SpeechIssue.unavailable}
            result.append(translated)
        }
        return TranslationReply(original:text,german:result.joined(separator:" "))
    }
}
