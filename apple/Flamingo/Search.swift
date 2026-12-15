import Foundation

// A port of web/app/search.js. Same normalising and the same ranking, so a query finds the same things on every app.
enum Search {
    static func norm(_ s: String?) -> String {
        guard var t = s?.lowercased() else { return "" }
        t = t.folding(options: .diacriticInsensitive, locale: nil)
        t = t.replacingOccurrences(of: "['’`]", with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: "[^a-z0-9$]+", with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }
    static func score(_ text: String?, _ q: String) -> Double { rank(norm(text), q) }
    // the shops' names, normalised once: there are over a thousand
    private static let shops: [(p: Place, t: String, en: String)] = D.shops.map { ($0, norm($0.name), norm($0.en)) }
    private static func rank(_ t: String, _ q: String) -> Double {
        if t.isEmpty || q.isEmpty { return 0 }
        if t == q { return 100 }
        if t.hasPrefix(q) { return 80 }
        if (" " + t).contains(" " + q) { return 60 }
        if t.contains(q) { return 40 }
        let words = q.split(separator: " "), tw = t.split(separator: " ")
        if words.count > 1 && words.allSatisfy({ w in tw.contains { $0.hasPrefix(w) } }) { return 30 }
        return 0
    }
    // How many letters to change, add, drop or swap to turn one word into another.
    static func typos(_ x: String, _ y: String) -> Int {
        let a = Array(x), b = Array(y)
        if a.isEmpty || b.isEmpty { return max(a.count, b.count) }
        var prev2: [Int] = [], prev = Array(0...b.count)
        for i in 1...a.count {
            var row = [i]
            for j in 1...b.count {
                var v = min(prev[j] + 1, row[j - 1] + 1)
                v = min(v, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { v = min(v, prev2[j - 2] + 1) }
                row.append(v)
            }
            prev2 = prev; prev = row
        }
        return prev[b.count]
    }
    // Only used when nothing matched: every query word is close to a word in the text. One slip from four letters, two from eight.
    static func near(_ text: String, _ q: String) -> Bool {
        let tw = norm(text).split(separator: " ").map(String.init)
        return q.split(separator: " ").map(String.init).allSatisfy { w in
            let ok = w.count >= 8 ? 2 : w.count >= 4 ? 1 : 0
            return tw.contains { x in x.hasPrefix(w) || (ok > 0 && x.first == w.first && x.count >= 4 && typos(w, x) <= ok) }
        }
    }
    enum Hit: Hashable {
        case place(Place), region(Region), mission(Mission), collectible(Collectible), layer(Layer), shop(Place)
        var type: Int { switch self { case .place: 0; case .region: 1; case .mission: 2; case .collectible: 3; case .layer: 4; case .shop: 5 } }
    }
    // best first, at most `limit` of each type, so many places never push the missions out
    static func run(_ query: String, spoilers: Bool, limit: Int = 60) -> [Hit] {
        let q = norm(query)
        if q.isEmpty { return [] }
        var out: [(Hit, Double, String)] = []
        for p in D.data.places {
            var s = max(score(p.name, q), score(p.en, q))
            if s == 0 { s = max(score(D.cats[p.cat]?.one, q), score(D.cats[p.cat]?.name, q), score(D.cats[p.cat]?.en, q), score(p.kind, q)) * 0.5 }
            if s == 0 { s = score(p.region.flatMap { D.regions[$0]?.name }, q) * 0.4 }
            if s == 0 { s = score(p.note, q) * 0.3 }
            if s > 0 { out.append((.place(p), s + (p.pinned ? 1 : 0) + (p.cat == "district" ? 2 : 0), p.name)) }
        }
        for r in D.data.regions {
            let s = max(score(r.name, q), score(r.short, q))
            if s > 0 { out.append((.region(r), s + 5, r.name)) }
        }
        for m in D.data.missions {
            var s = spoilers && m.name != nil ? score(m.name, q) : 0
            if s == 0 { s = max(score("chapter \(m.chapter) mission \(m.n)", q), score("capitulo \(m.chapter) mision \(m.n)", q)) * 0.6 }
            if s == 0 && spoilers { s = score(m.chapterTitle, q) * 0.3 }
            if s > 0 { out.append((.mission(m), s, m.name ?? "")) }
        }
        for c in D.data.collectibles {
            let s = max(score(c.name, q), score(c.en, q))
            if s > 0 { out.append((.collectible(c), s, c.name)) }
        }
        // a kind of shop by its name or what else people call it, then single shops by name
        for l in D.data.layers where spoilers || l.spoiler != true {
            let s = max(score(l.name, q), score(l.one, q), (" " + norm(l.also)).contains(" " + q) ? 55 : 0)
            if s > 0 { out.append((.layer(l), s + 5, l.name)) }
        }
        for (p, t, en) in shops where spoilers || D.layers[p.set ?? ""]?.spoiler != true {
            let s = max(rank(t, q), rank(en, q)) * 0.9
            if s > 0 { out.append((.shop(p), s, p.name)) }
        }
        if out.isEmpty {
            for l in D.data.layers where near(l.name, q) && (spoilers || l.spoiler != true) { out.append((.layer(l), 10, l.name)) }
            for r in D.data.regions where near(r.name, q) { out.append((.region(r), 10, r.name)) }
            for p in D.data.places where near(p.name, q) { out.append((.place(p), 10, p.name)) }
            for c in D.data.collectibles where near(c.name, q) { out.append((.collectible(c), 10, c.name)) }
            if spoilers { for m in D.data.missions { if let name = m.name, near(name, q) { out.append((.mission(m), 10, name)) } } }
        }
        var n = [0, 0, 0, 0, 0, 0]
        return out.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.2 < $1.2 }.map(\.0).filter { n[$0.type] += 1; return n[$0.type] <= limit }
    }
}
