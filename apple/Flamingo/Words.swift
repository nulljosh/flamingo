import Foundation

// The apps in English or Spanish, from the same file as the site (web/data/es.json, written in scripts/es.mjs). English text
// is the key: tr("Back") is "Atrás" when the phone or Mac runs Flamingo in Spanish. Blanks like {n} are filled in here.
struct Words: Decodable {
    let ui, data, also, names, notes, spots: [String: String]

    static let lang = Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true ? "es" : "en"
    static let es: Words? = lang == "es" ? load() : nil
    static func load() -> Words? {
        guard let url = Bundle.main.url(forResource: "es", withExtension: "json"), let d = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Words.self, from: d)
    }
    // "won" after a count: Spanish needs the plural, "0 de 29 ganadas"
    static func many(_ done: String) -> String { done.lowercased() + (es == nil ? "" : "s") }
    static func spot(_ name: String) -> String { es?.spots[name] ?? name }
    // "Safehouses & garages" on a small button
    static func short(_ name: String) -> String { name.components(separatedBy: " & ")[0].components(separatedBy: " y ")[0].components(separatedBy: ",")[0] }

    // Puts the map data into Spanish where it has any. Names keep their English in `en`, so a search finds either.
    func translate(_ d: inout Leonida) {
        func t(_ s: String) -> String { data[s] ?? s }
        func tick(_ k: Category.Tick?) -> Category.Tick? { k.map { .init(todo: t($0.todo), done: t($0.done)) } }
        d.disclaimer = t(d.disclaimer); d.tips = d.tips?.mapValues { $0.map(t) }
        for i in d.categories.indices { let c = d.categories[i]; d.categories[i].en = "\(c.name) \(c.one)"; d.categories[i].name = t(c.name); d.categories[i].one = t(c.one); d.categories[i].tick = tick(c.tick) }
        for i in d.layerGroups.indices { d.layerGroups[i].name = t(d.layerGroups[i].name) }
        for i in d.hundred.indices { d.hundred[i].name = t(d.hundred[i].name); for k in d.hundred[i].rows.indices { d.hundred[i].rows[k].name = t(d.hundred[i].rows[k].name) } }
        for i in d.layers.indices {
            let l = d.layers[i]
            d.layers[i].also = "\(l.name) \(l.one) \(l.also) \(also[l.id] ?? "")"
            d.layers[i].name = t(l.name); d.layers[i].one = t(l.one); d.layers[i].note = t(l.note); d.layers[i].tick = tick(l.tick)
        }
        for i in d.regions.indices { d.regions[i].blurb = t(d.regions[i].blurb); d.regions[i].inspiration = t(d.regions[i].inspiration) }
        for i in d.collectibles.indices { let c = d.collectibles[i]; d.collectibles[i].en = c.name; d.collectibles[i].name = t(c.name); d.collectibles[i].note = t(c.note); d.collectibles[i].one = c.one.map(t) }
        for i in d.places.indices { let p = d.places[i]; d.places[i].en = p.name; d.places[i].name = names[p.id] ?? p.name; d.places[i].note = notes[p.id] ?? t(p.note) }
    }
}

func tr(_ s: String, _ v: KeyValuePairs<String, Any> = [:]) -> String {
    v.reduce(Words.es?.ui[s] ?? s) { $0.replacingOccurrences(of: "{\($1.key)}", with: "\($1.value)") }
}
