import SwiftUI

// The few things iPhone and Mac do differently, so every screen can be written once.

extension Color {
    #if os(macOS)
    static let softFill = Color.primary.opacity(0.08)
    static let faint = Color(nsColor: .tertiaryLabelColor)
    static let page = Color.mode("#f3f5f8", "#1b1e22")   // the system's own window grey picks up the wallpaper's colour
    static let card = Color.primary.opacity(0.05)
    static let paper = Color(nsColor: .textBackgroundColor)
    #else
    static let softFill = Color(uiColor: .tertiarySystemFill)
    static let faint = Color(uiColor: .tertiaryLabel)
    static let page = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let paper = Color(uiColor: .systemBackground)
    #endif
    // one colour for light mode, one for dark
    static func mode(_ light: String, _ dark: String) -> Color {
        #if os(macOS)
        Color(nsColor: NSColor(name: nil) { NSColor(Color(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)) })
        #else
        Color(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
        #endif
    }
}

// How tall the main buttons are: a thumb's width on iPhone, a pointer's on Mac.
enum Size {
    #if os(macOS)
    static let phone = false
    static let button: CGFloat = 34, field: CGFloat = 32, close: CGFloat = 26, tick: CGFloat = 36, badge: CGFloat = 44, tile: CGFloat = 40
    #else
    static let phone = true
    static let button: CGFloat = 48, field: CGFloat = 44, close: CGFloat = 30, tick: CGFloat = 48, badge: CGFloat = 52, tile: CGFloat = 48
    #endif
}

// How much of something is done. Empty means empty: the system's bar shows a dot at zero on Mac.
struct Bar: View {
    let n: Double, of: Double, tint: Color
    init(_ n: Int, of: Int, _ tint: Color) { self.n = Double(n); self.of = Double(max(1, of)); self.tint = tint }
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color.softFill)
            if n > 0 { Capsule().fill(tint).frame(width: max(g.size.height, g.size.width * min(1, n / of))) }
        }
        .frame(height: 5)
        .accessibilityElement().accessibilityLabel(tr("Progress")).accessibilityValue(tr("{n} of {t}", ["n": Int(n), "t": Int(of)]))
    }
}

// The small print under a section.
struct Note: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        #if os(macOS)
        Text(text).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
        #else
        Text(text)
        #endif
    }
}

// A scrolling page of grouped rows: an inset grouped List on iPhone, a grouped Form (as in System Settings) on Mac.
struct CardList<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        #if os(macOS)
        Form { content }.formStyle(.grouped).scrollContentBackground(.hidden)
        #else
        List { content }.listStyle(.insetGrouped).scrollContentBackground(.hidden)
            .contentMargins(.top, 8, for: .scrollContent).listSectionSpacing(20).scrollDismissesKeyboard(.immediately)
            .background(Color.page.ignoresSafeArea())
        #endif
    }
}

// A row that opens another card. On Mac the panel keeps its own back button, so the row asks the panel to open it.
struct RowLink<Label: View>: View {
    let value: Route
    @ViewBuilder let label: Label
    #if os(macOS)
    @Environment(\.openCard) private var openCard
    var body: some View {
        Button { openCard(value) } label: {
            HStack(spacing: 8) {
                label
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    #else
    var body: some View { NavigationLink(value: value) { label } }
    #endif
}

// One of several tiles in a single row. Links there would all open at once on iPhone, so each tile is a button.
struct TileLink<Label: View>: View {
    let value: Route
    @ViewBuilder let label: Label
    @Environment(\.openCard) private var openCard
    var body: some View { Button { openCard(value) } label: { label.contentShape(Rectangle()) }.buttonStyle(.plain) }
}

private struct OpenCardKey: EnvironmentKey { static let defaultValue: (Route) -> Void = { _ in } }
extension EnvironmentValues { var openCard: (Route) -> Void { get { self[OpenCardKey.self] } set { self[OpenCardKey.self] = newValue } } }

extension View {
    // a card's close button and small title; the Mac panel draws its own header
    @ViewBuilder func cardChrome() -> some View {
        #if os(macOS)
        self
        #else
        self.toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }.navigationBarTitleDisplayMode(.inline)
        #endif
    }
    @ViewBuilder func inlineTitle() -> some View {
        #if os(macOS)
        self
        #else
        self.navigationBarTitleDisplayMode(.inline)
        #endif
    }
    @ViewBuilder func noNavigationBar() -> some View {
        #if os(macOS)
        self
        #else
        self.toolbar(.hidden, for: .navigationBar)
        #endif
    }
    @ViewBuilder func emailField() -> some View {
        #if os(macOS)
        self.textContentType(.username).autocorrectionDisabled()
        #else
        self.textContentType(.emailAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
        #endif
    }
    @ViewBuilder func numberField() -> some View {
        #if os(macOS)
        self.textFieldStyle(.plain)
        #else
        self.keyboardType(.decimalPad)
        #endif
    }
    // iOS 26 shades the edge of a scrolling row, which draws a hard line across the map
    @ViewBuilder func noEdgeShade() -> some View {
        #if compiler(>=6.2) && os(iOS)
        if #available(iOS 26, *) { self.scrollEdgeEffectHidden(true, for: .all) } else { self }
        #else
        self
        #endif
    }
    // the pointer's tooltip on Mac
    @ViewBuilder func hoverName(_ s: String) -> some View {
        #if os(macOS)
        self.help(s)
        #else
        self
        #endif
    }
}

enum Haptics {
    static func tap() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
}

#if os(macOS)
// The search box takes the keyboard. Asking SwiftUI isn't always enough: when the sidebar keeps it, or gets it back as the
// window comes to the front, the letters you type pick regions there.
enum SearchBox {
    private static func field(in v: NSView) -> NSTextField? {
        if let f = v as? NSTextField, f.isEditable, !f.isHidden { return f }
        for s in v.subviews { if let f = field(in: s) { return f } }
        return nil
    }
    static func focus(_ window: NSWindow? = nil) {
        guard let w = window ?? NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }), !(w.firstResponder is NSTextView),
              let v = w.contentView, let f = field(in: v), w.makeFirstResponder(f) else { return }
        if let e = w.firstResponder as? NSTextView { e.setSelectedRange(NSRange(location: e.string.utf16.count, length: 0)) }   // keep what's typed
    }
}
#endif
