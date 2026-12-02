import SwiftUI
import WidgetKit

private let adaptixAppGroup = "group.com.example.contextosFlutter"

struct AdaptixHomeEntry: TimelineEntry {
    let date: Date
    let liveMode: Bool
    let context: String
    let battery: Int
    let network: String
    let noise: String
    let updatedAt: String
}

struct AdaptixHomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> AdaptixHomeEntry {
        AdaptixHomeEntry(
            date: Date(),
            liveMode: false,
            context: "No live context",
            battery: 0,
            network: "Unknown",
            noise: "Unavailable",
            updatedAt: "Not updated"
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (AdaptixHomeEntry) -> Void) {
        completion(readEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AdaptixHomeEntry>) -> Void) {
        let entry = readEntry()
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(900))))
    }

    private func readEntry() -> AdaptixHomeEntry {
        let defaults = UserDefaults(suiteName: adaptixAppGroup)
        return AdaptixHomeEntry(
            date: Date(),
            liveMode: defaults?.bool(forKey: "liveMode") ?? false,
            context: defaults?.string(forKey: "context") ?? "No live context",
            battery: defaults?.integer(forKey: "battery") ?? 0,
            network: defaults?.string(forKey: "network") ?? "Unknown",
            noise: defaults?.string(forKey: "noise") ?? "Unavailable",
            updatedAt: defaults?.string(forKey: "updatedAt") ?? "Not updated"
        )
    }
}

struct AdaptixHomeWidgetView: View {
    let entry: AdaptixHomeProvider.Entry

    var body: some View {
        Link(destination: URL(string: "adaptix://home")!) {
            VStack(alignment: .leading, spacing: 8) {
                Text(entry.liveMode ? "LIVE ANALYSIS" : "ANALYSIS OFF")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.65, green: 0.29, blue: 0.20))
                Text(entry.context.replacingOccurrences(of: "_", with: " ").capitalized)
                    .font(.system(size: 19, weight: .bold, design: .serif))
                    .lineLimit(1)
                    .foregroundStyle(Color(red: 0.10, green: 0.10, blue: 0.09))
                if entry.liveMode {
                    Text("\(entry.battery)% battery  |  \(entry.network)")
                    Text("Noise: \(entry.noise)")
                } else {
                    Text("Open Adaptix to start live analysis.")
                }
                Spacer(minLength: 0)
                Text("Updated \(entry.updatedAt)")
                    .font(.system(size: 9, design: .monospaced))
                    .lineLimit(1)
            }
            .font(.system(size: 11))
            .foregroundStyle(Color(red: 0.44, green: 0.44, blue: 0.41))
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color(red: 0.95, green: 0.94, blue: 0.91))
        }
    }
}

@main
struct AdaptixHomeWidget: Widget {
    let kind = "AdaptixHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AdaptixHomeProvider()) { entry in
            AdaptixHomeWidgetView(entry: entry)
        }
        .configurationDisplayName("Adaptix live context")
        .description("See the latest Adaptix readings and open the dashboard.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
