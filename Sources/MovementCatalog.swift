import Foundation

enum MovementCatalog {
  static let highlightThreshold = 9
  // These covers ship with the app, so the opening rows work offline.
  static let featured = [
    "Ukiyo-e", "Impressionism", "Futurism", "Mughal painting",
    "Abstraction", "Baroque", "Rinpa", "Ming dynasty",
    "Qing painting", "Post-Impressionism", "Persian miniature", "Symbolism",
  ]

  // The index records editorial decisions per object. Adding another work by
  // an artist or changing the wording of a museum tag never transfers a style.
  struct Gallery: Decodable {
    let cover: String
    let primary, also: [String]
  }

  static let galleries: [String: Gallery] = {
    let file = resources.appendingPathComponent("movements.json")
    return try! JSONDecoder().decode([String: Gallery].self, from: Data(contentsOf: file))
  }()
  static let labels: [String: String] = {
    var labels = [String: String]()
    for (name, gallery) in galleries {
      for id in gallery.primary { labels[id] = name }
    }
    return labels
  }()
  static let additional: [String: [String]] = {
    var links = [String: [String]]()
    for name in galleries.keys.sorted() {
      for id in galleries[name]!.also { links[id, default: []].append(name) }
    }
    return links
  }()
}

struct MovementSummary: Identifiable {
  let name: String
  let cover: Work
  let count: Int
  var id: String { name }
}

extension MovementCatalog {
  // Lead with the curated cover. Spread repetitions of the same artist or
  // manuscript across the gallery instead of showing one museum's entire run.
  static func arrange(_ works: [Work], named name: String) -> [Work] {
    guard works.count > 1 else { return works }
    let gallery = galleries[name]
    let byID = Dictionary(uniqueKeysWithValues: works.map { ($0.id, $0) })
    let cover = gallery.flatMap { byID[$0.cover] }
    let curated = works.filter { $0.featured || $0.building != nil }
    let orderedIDs = (gallery?.primary ?? []) + (gallery?.also ?? [])
    let ordered = orderedIDs.compactMap { byID[$0] }
    var used = Set<String>()
    let priority = [cover].compactMap { $0 } + curated + ordered + works
    var groups = [String: [Work]]()
    var order = [String]()
    for work in priority where used.insert(work.id).inserted {
      let key = work.artist == "Unidentified artist" ? work.museum + work.year : work.artist
      if groups[key] == nil { order.append(key) }
      groups[key, default: []].append(work)
    }
    var result = [Work]()
    var i = 0
    while !order.isEmpty {
      order = order.filter { key in
        guard let bucket = groups[key], i < bucket.count else { return false }
        result.append(bucket[i])
        return i + 1 < bucket.count
      }
      i += 1
    }
    return result
  }

  static func summaries(
    index: CatalogIndex, sites: [Work], discipline: Discipline, query: String = ""
  ) -> [MovementSummary] {
    let words = query.split(whereSeparator: \.isWhitespace)
    let extras = Dictionary(grouping: sites.filter { !$0.movement.isEmpty }, by: \.movement)
    var names = Set(extras.keys)
    for key in index.groups.keys {
      if case .movement(let name) = key { names.insert(name) }
    }
    return names.sorted().compactMap { name in
      let group = (index.groups[.movement(name)] ?? []) + (extras[name] ?? [])
      let works = group.filter(discipline.includes)
      guard let cover = works.first else { return nil }
      if !words.isEmpty {
        func matches(_ text: String) -> Bool {
          words.allSatisfy { text.localizedStandardContains(String($0)) }
        }
        guard matches(name) || works.contains(where: { matches($0.artist) }) else { return nil }
      }
      return MovementSummary(name: name, cover: cover, count: works.count)
    }
  }

  // These routes are suggestions for comparison, never movement assignments.
  static let routes = [
    ["Precisionism", "American modernism", "Cubism", "Abstraction", "Modernism"],
    ["Viennese modernism", "Vienna Secession", "Expressionism", "Symbolism", "School of Paris"],
    ["School of Paris", "Cubism", "Post-Impressionism", "Modernism"],
    ["Les Nabis", "Post-Impressionism", "Neo-Impressionism", "Symbolism", "Ukiyo-e"],
    ["Impressionism", "American Impressionism", "Neo-Impressionism", "Ashcan School"],
    ["Ashcan School", "Realism", "American modernism", "Cleveland School"],
    ["Hudson River School", "American West", "Romanticism", "Travel sketching"],
    ["American Barbizon", "Barbizon school", "Tonalism", "Hudson River School"],
    ["Aestheticism", "Tonalism", "Etching revival", "Ukiyo-e"],
    ["Early Netherlandish painting", "Northern Renaissance", "Gothic painting", "Manuscript painting"],
    ["Dutch Golden Age", "Baroque", "Trompe-l’œil", "Realism"],
    ["Venetian school", "Renaissance", "Mannerism", "Baroque", "Vedute"],
    ["Vedute", "Travel sketching", "Architectural drawing", "Romanticism"],
    ["Rococo", "Neoclassicism", "Academic art", "Ornamental design", "Georgian portraiture"],
    ["Life drawing", "Academic art", "Renaissance", "Expressionism"],
    ["East Asian calligraphy", "Muromachi ink painting", "Southern Song", "Yuan dynasty", "Ming dynasty"],
    ["Meiji art", "Edo painting", "Ukiyo-e", "Rinpa"],
    ["Mandalas", "Nepalese mandala", "Himalayan manuscripts", "Tibetan painting"],
    ["Jain manuscripts", "Himalayan manuscripts", "Manuscript painting", "Islamic illumination"],
    ["Rajasthani painting", "Deccan painting", "Pahari painting", "Mughal painting", "Kalighat painting"],
    ["Naïve art", "Folk art", "Costumbrismo", "Kalighat painting"],
    ["Roman fresco", "Teotihuacan", "Egyptian facsimile", "Roman Egypt"],
    ["Icon painting", "Cretan icon", "Byzantine icon", "Ethiopian icon painting", "Gothic painting"],
    ["American West", "Plains ledger art", "Travel sketching", "Early American portraiture"],
    ["Early American portraiture", "Georgian portraiture", "Portrait miniatures", "Folk art"],
    ["Botanical illustration", "Rinpa", "Ming dynasty", "Ornamental design"],
    ["Carriage design", "Architectural drawing", "Ornamental design", "Precisionism"],
    ["Orientalism", "Academic art", "Travel sketching", "Romanticism"],
    ["Impressionism", "Post-Impressionism", "Realism", "Ukiyo-e", "Romanticism"],
    ["Renaissance", "Northern Renaissance", "Baroque", "Realism", "Romanticism"],
    ["Symbolism", "Surrealism", "Vienna Secession", "Expressionism", "Romanticism"],
    ["Futurism", "Cubism", "Orphism", "Constructive art", "American modernism"],
    ["De Stijl", "Bauhaus", "Constructivism", "Suprematism", "Abstraction", "Modernism"],
    ["American modernism", "Modernism", "Abstraction", "Folk art", "Expressionism"],
    ["Organic architecture", "Modernism", "Sukiya", "Contemporary"],
    ["Deconstructivism", "High-tech architecture", "Contemporary", "Expressionism", "Bauhaus"],
    ["Qing painting", "Ming dynasty", "Southern Song", "Muromachi ink painting"],
    ["Edo painting", "Rinpa", "Ukiyo-e", "Muromachi ink painting", "Sukiya"],
    ["Chaekgeori", "Joseon painting", "Goryeo painting", "Qing painting"],
    ["Pahari painting", "Mughal painting", "Persian miniature", "Manuscript painting"],
    ["Persian drawing", "Persian painting", "Persian miniature", "Islamic calligraphy", "Islamic illumination"],
    ["Islamic illumination", "Islamic calligraphy", "Manuscript painting", "Ethiopian illumination"],
    ["Cretan icon", "Byzantine icon", "Ethiopian icon painting", "Ethiopian illumination", "Roman Egypt"],
    ["Nepalese mandala", "Tibetan painting", "Goryeo painting", "Pahari painting"],
    ["Teotihuacan", "Egyptian facsimile", "Roman Egypt", "Folk art"],
  ]

  static func related(
    to name: String, in cards: [MovementSummary], excluding: Set<String> = []
  ) -> [MovementSummary] {
    let lookup = Dictionary(uniqueKeysWithValues: cards.map { ($0.name, $0) })
    var seen = Set([name])
    var result = [MovementSummary]()
    for route in routes where route.contains(name) {
      for other in route where seen.insert(other).inserted {
        if let card = lookup[other], card.cover.id != lookup[name]?.cover.id,
          !excluding.contains(card.cover.id) { result.append(card) }
      }
    }
    return Array(result.prefix(4))
  }

  // Compare visual features without enlarging the historical category.
  static func comparisons(
    for works: [Work], discipline: Discipline, related: [MovementSummary]
  ) -> [Work] {
    let excluded = Set(works.map(\.workID) + related.map { $0.cover.workID })
    let examples = works.map { (Set(Taste.traits($0.id)), $0.concepts, Library.visualMatches[$0.id] ?? []) }
    let pool = (Catalog.feature + Architecture.covers).filter {
      discipline.includes($0) && !$0.movement.isEmpty && !excluded.contains($0.workID)
    }
    let scores = pool.compactMap { candidate -> (Work, Int)? in
      let traits = Set(Taste.traits(candidate.id))
      let score = examples.map { tags, ideas, near in
        let similarity = 10 - (near.firstIndex(of: candidate.id) ?? 10)
        let common = traits.intersection(tags).count + candidate.concepts.intersection(ideas).count
        return similarity + 4 * common
      }.max() ?? 0
      return score > 0 ? (candidate, score) : nil
    }
    var seen = Set<String>()
    let ordered = scores.sorted { $0.1 > $1.1 }.map { $0.0 }
    return Array(ordered.filter { seen.insert($0.movement).inserted }.prefix(5))
  }
}
