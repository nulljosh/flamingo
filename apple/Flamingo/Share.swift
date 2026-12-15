import SwiftUI

// A port of web/app/share.js: a mission is one of your pins sent to a friend. Where it is, its name, a line from you and
// your first name all travel in the link, so nothing is kept on a server.
enum Errand {
    static let maxName = 60, maxNote = 300, maxFrom = 30
    // no line breaks, control characters or marks that flip the text's direction
    static func clean(_ s: String, _ n: Int) -> String {
        func bad(_ u: Unicode.Scalar) -> Bool { u.value < 0x20 || u.value == 0x7f || (0x200b...0x200f).contains(u.value) || (0x2028...0x202e).contains(u.value) || (0x2066...0x2069).contains(u.value) }
        var out = String.UnicodeScalarView(), gap = false
        for u in s.unicodeScalars { if bad(u) { if !gap { out.append(" ") }; gap = true } else { out.append(u); gap = false } }
        let t = String(out).trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.prefix(n)
        return String(String.UnicodeScalarView(t))
    }
    // the characters JavaScript's encodeURIComponent leaves alone
    private static let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    static func encode(x: Double, y: Double, name: String, note: String, from: String) -> String {
        var words = [clean(name, maxName), clean(note, maxNote), clean(from, maxFrom)]
        while words.count > 1, words.last == "" { words.removeLast() }
        return ([String(Int((x * 10).rounded())), String(Int((y * 10).rounded()))] + words.map { $0.addingPercentEncoding(withAllowedCharacters: plain) ?? "" }).joined(separator: "/")
    }
    static func link(_ p: Store.MyPin, from: String) -> URL {
        let name = p.name == tr("My pin") ? "" : p.name
        return URL(string: "https://flamingo.jaybulb.com/app/#go/" + encode(x: p.x, y: p.y, name: name, note: p.note, from: from)) ?? URL(string: "https://flamingo.jaybulb.com/app/")!
    }
    static func sentBy(_ from: String) -> String { from.isEmpty ? tr("Mission from a friend") : tr("Mission from {x}", ["x": from]) }
}

// what your friend will see when they open the link
struct MissionCard: View {
    let name: String, note: String, from: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("New mission")).font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.28), in: Capsule()).padding(.bottom, 8)
            Text(name.isEmpty ? tr("Meet me here") : name).font(.title2.bold())
            Text(Errand.sentBy(from)).font(.body.weight(.semibold))
            if !note.isEmpty { Text(note).font(.body).padding(.top, 8) }
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(20)
        .background(LinearGradient(colors: [Color(hex: "#b5135c"), Color(hex: "#d0206a"), Color(hex: "#c93a26")], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// Send one of your pins as a mission. The preview is the card your friend gets.
struct SendScreen: View {
    let id: String
    @EnvironmentObject var store: Store
    var body: some View {
        if let p = store.s.pins?.first(where: { $0.id == id }) {
            let me = Errand.clean(store.s.me ?? "", Errand.maxFrom)
            CardList {
                Section {
                    MissionCard(name: p.name == tr("My pin") ? "" : p.name, note: Errand.clean(p.note, Errand.maxNote), from: me)
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                Section {
                    TextField(tr("Your first name (optional)"), text: Binding(get: { store.s.me ?? "" }, set: { store.s.me = String($0.prefix(Errand.maxFrom)) }))
                        .accessibilityLabel(tr("Your first name"))
                } footer: { Note(tr("Your friend's map opens on this card. The pin, the note and your name travel in the link and nowhere else.")) }
                Section {
                    ShareLink(item: Errand.link(p, from: me)) {
                        Label(tr("Send"), systemImage: "square.and.arrow.up").font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button)
                            .foregroundStyle(.white).background(Color.pink, in: Capsule())
                    }
                    .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
            }
            .cardChrome()
        }
    }
}
