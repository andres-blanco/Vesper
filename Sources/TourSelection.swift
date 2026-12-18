import Foundation

enum TourSelection {
  private static let stopWords: Set<String> = [
    "the", "and", "for", "how", "why", "can", "art", "use", "you", "our", "all", "are", "was",
    "that", "this", "with", "about", "through", "from", "what", "tour", "show", "learn",
    "paintings", "painting", "guide", "history", "movements", "different", "teach", "want",
    "between", "some", "make", "give", "chronological", "your", "works", "explain", "into",
    "artists", "artist", "painters", "painter", "beginners", "beginner", "using", "look",
  ]

  // “Still Life” is a common subject. “Claude Monet” is also the title of a Renoir.
  // Neither is enough on its own to justify bringing back a seen painting.
  private static let ambiguousTitles: Set<String> = {
    var seen = Set(Catalog.all.map { $0.artist.lowercased() })
    var shared = Set<String>()
    for work in Catalog.all {
      let title = work.title.lowercased()
      if !seen.insert(title).inserted { shared.insert(title) }
    }
    return shared
  }()

  private static func words(_ value: String) -> [String] {
    value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
      .split { !$0.isLetter && !$0.isNumber }.map(String.init)
  }

  // Run the catalog scan off the main actor. Only the resulting public records go to the guide.
  static func candidates(for topic: String, excluding used: Set<String>, discipline: Discipline = .all, sources: Catalog.Sources = .standard) async -> [Work] {
    let tokens = words(topic)
    let phrase = " " + tokens.joined(separator: " ") + " "
    let keys = Set(tokens.filter { $0.count >= 3 && !stopWords.contains($0) })
    func mentions(_ name: String) -> Bool {
      !name.isEmpty && phrase.contains(" " + words(name).joined(separator: " ") + " ")
    }

    // Related artists can provide context when a movement has few examples.
    var movements = [String: Set<String>]()
    for work in Catalog.feature
    where mentions(work.movement) && ArtistDiscovery.eligible(work.artist) {
      movements[work.artist, default: []].insert(work.movement)
    }
    var matches = [(score: Int, work: Work)]()
    var missing = [String: Work]()
    var covered = Set<String>()
    let index = Catalog.terms
    if discipline == .architecture {
      return Architecture.covers.filter { !used.contains($0.id) || mentions($0.title) }.shuffled()
    }
    let pool = sources.all.filter(discipline.includes).shuffled()
    for work in pool where !keys.isEmpty {
      if Task.isCancelled { return [] }
      let related = movements.isEmpty ? nil : movements[work.artist]
      let data = index[work.id] ?? sources.extraTerms[work.id] ?? ""
      guard related != nil || keys.contains(where: { data.contains($0) }) else { continue }
      let terms = Set(data.split { !$0.isLetter && !$0.isNumber }.map(String.init))
      let hits = keys.filter { terms.contains($0) || terms.contains($0 + "s") }
      guard related != nil || !hits.isEmpty else { continue }

      // Parenthetical attributions such as “Master of the Kress Landscapes”
      // must not turn a subject search into an explicit artist request.
      let name = work.artist.prefix { $0 != "(" }
      let surname = words(String(name)).last ?? ""
      let namedArtist = hits.contains(surname) && ArtistDiscovery.eligible(work.artist)
      let namedMovement = mentions(work.movement) ? work.movement : work.otherMovements.first(where: mentions)
      let namedTitle =
        mentions(work.title)
        && (namedArtist
          || (words(work.title).count > 1
            && !ambiguousTitles.contains(work.title.lowercased())))
      let focus = namedArtist ? surname : namedMovement
      if used.contains(work.id) && !namedTitle {
        // Keep one example in reserve for an otherwise absent artist or movement.
        if let focus { missing[focus] = work }
        continue
      }
      if let focus { covered.insert(focus) }
      if let related { covered.formUnion(related) }
      var score = hits.count
      if related != nil { score += 3 }
      if focus != nil { score += 10 }
      if namedTitle { score += 100 }
      matches.append((score, work))
    }
    for (focus, work) in missing where !covered.contains(focus) {
      matches.append((10, work))
    }

    // Shuffle before ranking so equal scores don't always favor the first museum.
    var result = matches.sorted { $0.score > $1.score }.prefix(96).map(\.work)
    if result.count >= 48 { return result }
    // Broad questions and sparse topics benefit from context across the collection.
    var selected = used.union(result.map(\.id))
    var counts = [String: Int]()
    func add(_ work: Work) {
      guard !selected.contains(work.id), counts[work.artist, default: 0] < 2 else { return }
      selected.insert(work.id)
      counts[work.artist, default: 0] += 1
      result.append(work)
    }
    for work in Catalog.feature.shuffled().prefix(12) { add(work) }
    for work in pool where !work.featured {
      add(work)
      if result.count >= 72 { break }
    }
    return result
  }
}
