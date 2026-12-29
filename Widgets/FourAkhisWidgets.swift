import WidgetKit
import SwiftUI
import Foundation

struct PrayerEntry:TimelineEntry {
    let date:Date
    let next:PrayerTime?
    let count:Int?
    let impulse:String
}
struct PrayerProvider:TimelineProvider {
    func placeholder(in context:Context)->PrayerEntry { PrayerEntry(date:Date(),next:nil,count:nil,impulse:NeutralImpulses.safe(1)) }
    func getSnapshot(in context:Context,completion:@escaping(PrayerEntry)->Void) {completion(entry(Date(),snapshot:WidgetSnapshot.load()))}
    func entry(_ now:Date,snapshot:WidgetSnapshot)->PrayerEntry {
        PrayerEntry(date:now,next:snapshot.times.filter{$0.time>now}.min(by:{$0.time<$1.time}),count:snapshot.dayKey == DayKey.make(now) && snapshot.completed >= 0 ? snapshot.completed:nil,impulse:snapshot.impulse(on:now))
    }
    func getTimeline(in context:Context,completion:@escaping(Timeline<PrayerEntry>)->Void) {
        let s=WidgetSnapshot.load(), now=Date(), c=Calendar.current
        let upcoming=s.times.map(\.time).filter{$0>now}
        let midnight=(1...8).compactMap{c.date(byAdding:.day,value:$0,to:c.startOfDay(for:now))}
        let dates=Array(Set([now]+upcoming+midnight)).sorted()
        let entries=dates.map{entry($0,snapshot:s)}
        completion(Timeline(entries:entries,policy:.after(c.date(byAdding:.day,value:1,to:c.startOfDay(for:now)) ?? now.addingTimeInterval(3600))))
    }
}
private struct PrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerEntry
    var body: some View {
        VStack(alignment: .leading, spacing: family == .accessoryRectangular ? 3 : 7) {
            Label("Nächstes Gebet", systemImage: "clock")
                .font(.caption2.weight(.medium)).foregroundStyle(.secondary)
                .lineLimit(1).widgetAccentable()
            if let p = entry.next {
                if family == .accessoryRectangular {
                    Text(p.prayer.rawValue + " · " + p.time.formatted(date: .omitted, time: .shortened))
                        .font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                    if let n = entry.count { Text("Heute \(n)/5 erfasst").font(.caption2).lineLimit(1) }
                    else { Text(p.time, style: .timer).font(.caption.monospacedDigit()).lineLimit(1) }
                } else {
                    Text(p.prayer.rawValue).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.8)
                    Text(p.time, style: .time).font(.title3.monospacedDigit())
                    if let n = entry.count {
                        ProgressView(value: Double(n), total: 5).widgetAccentable()
                        Text("Heute \(n)/5 erfasst").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Text(p.time, style: .timer).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("App öffnen").font(.headline)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(.fill.tertiary, for: .widget)
            .accessibilityElement(children: .combine)
    }
}
struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "nextPrayer", provider: PrayerProvider()) { PrayerWidgetView(entry: $0) }
            .configurationDisplayName("Nächstes Gebet")
            .description("Gebetszeit und optionaler Fortschritt.")
            .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}
private struct ImpulseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerEntry
    var body: some View {
        VStack(alignment: .leading, spacing: family == .accessoryRectangular ? 3 : 8) {
            Label("Wochenimpuls", systemImage: "sparkle")
                .font(.caption2.weight(.semibold)).foregroundStyle(.secondary).widgetAccentable()
            Text(entry.impulse)
                .font(family == .accessoryRectangular ? .caption.weight(.medium) : .headline)
                .minimumScaleFactor(0.85)
                .lineLimit(family == .accessoryRectangular ? 2 : 5)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(.fill.tertiary, for: .widget)
            .accessibilityElement(children: .combine)
    }
}
struct ImpulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "weeklyImpulse", provider: PrayerProvider()) { ImpulseWidgetView(entry: $0) }
            .configurationDisplayName("Wochenimpuls")
            .description("Neutrale, freigegebene Gedanken.")
            .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}
@main struct FourAkhisWidgets:WidgetBundle {
    var body:some Widget { NextPrayerWidget(); ImpulseWidget() }
}
