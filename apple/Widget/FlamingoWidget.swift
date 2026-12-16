import SwiftUI
import WidgetKit

@main
struct FlamingoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "map", provider: Provider()) { Face(progress: $0.progress) }
            .configurationDisplayName("Leonida")
            .description("The map, with what you have left and where to go next.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}

// Nothing here changes with the time: the app asks for a new picture when your progress changes.
struct Provider: TimelineProvider {
    struct Entry: TimelineEntry { let date = Date(); let progress: Little.Progress }
    func placeholder(in context: Context) -> Entry { Entry(progress: .init()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(progress: Little.saved() ?? .init())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [Entry(progress: Little.saved() ?? .init())], policy: .never)) }
}

struct Face: View {
    let progress: Little.Progress
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        LittleView(progress: progress, form: family == .systemSmall ? .small : family == .systemLarge ? .large : .medium, plain: mode != .fullColor)
            .containerBackground(for: .widget) { LittleView.sea }
            .widgetURL(progress.next.flatMap { family == .systemSmall ? nil : URL(string: "flamingo://place/\($0.id)") })
    }
}
