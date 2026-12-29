import SwiftUI

struct SummaryReply: Decodable {
    struct Point: Decodable { let text: String; let index: Int }
    let points: [Point]
}
extension TranslationClient {
    func summarize(_ passages: [String]) async throws -> [SummaryReply.Point] {
        let url = endpoint.deletingLastPathComponent().appendingPathComponent("summary")
        var request = URLRequest(url:url)
        request.httpMethod = "POST"
        request.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONEncoder().encode(["passages":passages])
        let (data,response) = try await URLSession.shared.data(for:request)
        guard let http = response as? HTTPURLResponse else { throw LiveError.invalidResponse }
        guard http.statusCode == 200 else { throw LiveError.server(http.statusCode) }
        let points = try JSONDecoder().decode(SummaryReply.self,from:data).points
        guard (1...5).contains(points.count), points.allSatisfy({ passages.indices.contains($0.index) }) else { throw LiveError.invalidResponse }
        return points
    }
}
struct SummaryCard: View {
    @EnvironmentObject var state: AppState
    let sermon: Sermon
    @State private var points: [SummaryReply.Point] = []
    @State private var busy = false
    @State private var errorText = ""
    @State private var matches: [Verse] = []
    @State private var checked = false
    var source: [TranscriptSegment] { sermon.segments.filter { !$0.isGap && !$0.german.isEmpty } }
    var body: some View {
        Panel {
            SectionHeading(title:"Kernaussagen der Khutba")
            if sermon.segments.contains(where: { $0.isGap }) { Text("Das Transkript enthält Lücken.").foregroundStyle(Theme.accent) }
            if points.isEmpty {
                Text("Beim Erstellen wird die deutsche Übersetzung über deinen Server an OpenAI gesendet. Die Zusammenfassung bleibt bis zum Schließen sichtbar.").font(.caption)
                GoldButton(title:busy ? "Wird zusammengefasst …" : "KI-Zusammenfassung erstellen",icon:"sparkles") {
                    busy = true
                    errorText = ""
                    Task {
                        defer { busy = false }
                        do {
                            let client = try TranslationClient(server:state.data.preferences.server,token:SecureCode.read())
                            points = try await client.summarize(source.map(\.german))
                        } catch { errorText = error.localizedDescription }
                    }
                }.disabled(busy || source.isEmpty)
                if !errorText.isEmpty { Text(errorText).font(.caption) }
            } else {
                ForEach(points.indices,id:\.self) { i in
                    let point = points[i]
                    let segment = source[point.index]
                    Text(point.text).font(.headline)
                    DisclosureGroup("Textstelle · " + segment.timestamp.formatted(date:.omitted,time:.standard)) {
                        Text(segment.german)
                        Text(segment.original).foregroundStyle(Theme.muted)
                    }
                }
            }
            Divider()
            Text("Quellenabgleich").font(.headline)
            Text("Die KI kann sich irren. Der lokale Abgleich sucht sechs hinterlegte arabische Koranstellen im Originaltranskript. Er prüft weder Auslegung noch Hadithe.").font(.caption)
            if checked {
                if matches.isEmpty { Text("Kein Texttreffer. Quellen bleiben ungeprüft.") }
                ForEach(matches) { verse in
                    Link("Texttreffer · " + verse.label, destination:URL(string:"https://quran.com/"+verse.id)!)
                    Text(verse.arabic)
                    Text("Sinngemäß: " + verse.meaning).font(.subheadline)
                }
            } else {
                Button("Arabischen Wortlaut lokal abgleichen") {
                    let original = source.map(\.original)
                    matches = Verse.all.filter { verse in original.contains { verse.matches($0) } }
                    checked = true
                }
            }
        }
    }
}
