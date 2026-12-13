import SwiftUI
import WidgetKit
struct HubEntry: TimelineEntry { let date: Date; let lesson: Lesson? }
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> HubEntry { HubEntry(date:Date(),lesson:nil) }
    func getSnapshot(in context: Context, completion: @escaping (HubEntry)->Void) { completion(entry(Date())) }
    func entry(_ date:Date) -> HubEntry { HubEntry(date:date,lesson:SharedStore.load().lessons.first{ !$0.cancelled && ($0.start ?? .distantPast) > date }) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<HubEntry>)->Void) { let now = Date(); let times = [now] + SharedStore.load().lessons.compactMap(\.start).filter{$0 > now && $0 < now.addingTimeInterval(86400)}.map{$0.addingTimeInterval(1)}; completion(Timeline(entries:Array(Set(times)).sorted().map{entry($0)},policy:.after(now.addingTimeInterval(3600)))) }
}
struct HubWidgetView: View { let entry: HubEntry; var body: some View { VStack(alignment:.leading,spacing:6) { Label("SchoolHub",systemImage:"graduationcap.fill").font(.caption.bold()).foregroundStyle(.blue); Spacer(minLength:0); Text(entry.lesson?.subject ?? "Keine Daten").font(.headline); Text(entry.lesson?.time ?? "App öffnen").font(.caption); if let l = entry.lesson { Text(l.room).font(.caption2); if let d = l.start { Text(d,style:.relative).font(.caption2) } } }.frame(maxWidth:.infinity,alignment:.leading).containerBackground(.fill.tertiary,for:.widget) } }
@main struct SchoolHubWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind:"SchoolHubNext",provider:Provider()){HubWidgetView(entry:$0)}.configurationDisplayName("Nächste Stunde").description("Dein gespeicherter Stundenplan.").supportedFamilies([.systemSmall,.systemMedium]) } }
