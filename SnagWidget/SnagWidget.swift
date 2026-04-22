import WidgetKit
import SwiftUI
import SwiftData

// MARK: - Entry

struct SnagEntry: TimelineEntry {
    let date: Date
    let items: [SnagItem]
}

// MARK: - Provider

struct SnagProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnagEntry {
        SnagEntry(date: .now, items: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (SnagEntry) -> Void) {
        completion(SnagEntry(date: .now, items: fetchLatestItems()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnagEntry>) -> Void) {
        let entry = SnagEntry(date: .now, items: fetchLatestItems())
        let refresh = Calendar.current.date(byAdding: .minute, value: 15, to: .now)!
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }

    private func fetchLatestItems() -> [SnagItem] {
        guard let storeURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: "group.com.martharotter.snag")?
            .appendingPathComponent("snag.store") else { return [] }
        do {
            let schema = Schema([SnagItem.self])
            let config = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(container)
            var descriptor = FetchDescriptor<SnagItem>(
                sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
            )
            descriptor.fetchLimit = 3
            return try context.fetch(descriptor)
        } catch {
            return []
        }
    }
}

// MARK: - View

struct SnagWidgetEntryView: View {
    let entry: SnagEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Snag")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.bottom, 6)

            if entry.items.isEmpty {
                Spacer()
                Text("No items yet")
                    .font(itemFont)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer()
            } else {
                VStack(alignment: .leading, spacing: rowSpacing) {
                    ForEach(0..<3, id: \.self) { index in
                        if index < entry.items.count {
                            Text(entry.items[index].text)
                                .font(itemFont)
                                .lineLimit(family == .systemSmall ? 1 : 2)
                                .truncationMode(.tail)
                        } else {
                            Text("—")
                                .font(itemFont)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
        .padding(family == .systemSmall ? 14 : 16)
        .widgetURL(URL(string: "snag://open"))
    }

    private var itemFont: Font {
        family == .systemLarge ? .body : .subheadline
    }

    private var rowSpacing: CGFloat {
        switch family {
        case .systemSmall: return 6
        case .systemMedium: return 8
        default: return 12
        }
    }
}

// MARK: - Widget

struct SnagWidget: Widget {
    let kind = "SnagWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnagProvider()) { entry in
            SnagWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Snag")
        .description("Your last 3 captured items.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

// MARK: - Bundle

@main
struct SnagWidgetBundle: WidgetBundle {
    var body: some Widget {
        SnagWidget()
    }
}
