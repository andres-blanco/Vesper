import Foundation

// Keep the large, immutable catalog out of SwiftUI's task identity. Only snapshot
// the local records that can change while this gallery is open.
struct GallerySearch: Equatable {
  enum Source: Equatable {
    case catalog(sites: [Work])
    case works([Work])
  }

  let online: [Work]
  let source: Source
  let scope: CatalogScope
  let discipline: Discipline
  let query: String
  let timeline: Bool
  let sources: Catalog.Sources

  @MainActor init(_ lib: Library, conversationOwner: String? = nil, timeline: Bool = false) {
    scope = lib.scope
    online = lib.movementPage.works
    discipline = lib.discipline
    query = lib.query
    self.timeline = timeline
    sources = lib.sources
    switch lib.section {
    case "Collection":
      source = .works(lib.shelfWorks(conversationOwner: conversationOwner))
    case "Explore":
      switch scope {
      case .world:
        var extra = lib.sites.covers.filter { $0.mapPlace != nil }
        var seen = Set(extra.map(\.workID))
        let retained = (lib.archive.discovered ?? [:]).values.sorted { $0.id < $1.id }
        for work in [lib.mapFocus].compactMap({ $0 }) + lib.archive.saved + retained
        where work.creationPlace != nil && work.mapPlace != nil && Catalog.records[work.id] == nil
          && seen.insert(work.workID).inserted {
          extra.append(work)
        }
        source = .catalog(sites: extra)
      case .route(let id, _): source = .works(lib.routeWorks(id))
      case .artist:
        source = lib.artistGallery.map { .works($0.works) } ?? .catalog(sites: lib.sites.covers)
      case .all, .artists, .movements, .movement:
        source = .catalog(sites: lib.sites.covers)
      default: source = .catalog(sites: lib.sites.index.groups[scope] ?? [])
      }
    default: source = .works(lib.feature)
    }
  }

  private static let mapped = Catalog.mixed.filter { $0.mapPlace != nil }

  private var pool: [Work] {
    switch source {
    case .works(let works): return works
    case .catalog(let sites):
      switch scope {
      case .world: return sites + Self.mapped
      case .all, .artists:
        switch discipline {
        case .architecture: return sites + Architecture.covers
        case .painting: return sources.all
        case .all: return sites.isEmpty ? sources.mixed : sites + sources.mixed
        }
      case .movements: return []
      case .movement(let name):
        return (sources.index.groups[scope] ?? []) + sites.filter { $0.movement == name } + online
      case .artist(let name): return (sites + sources.all).filter { $0.artist == name }
      default: return sites + (sources.index.groups[scope] ?? [])
      }
    }
  }

  func matches() -> [Work] {
    let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    let keys = query.folding(options: options, locale: .current)
      .split(whereSeparator: \.isWhitespace).map(String.init)
    let works = pool
    if keys.isEmpty && discipline == .all && scope != .artists { return works }
    // Both sides are already folded. Keep canonical matching for non-ASCII queries.
    let comparison: String.CompareOptions =
      keys.allSatisfy { $0.utf8.allSatisfy { $0 < 128 } } ? .literal : []
    let index = keys.isEmpty || scope == .artists ? [:] : Catalog.terms
    var matches = [Work]()
    for work in works {
      if Task.isCancelled { return [] }
      guard discipline.includes(work) else { continue }
      let artist = scope == .artists ? work.artist : nil
      if artist == Building.uncredited { continue }
      if !keys.isEmpty {
        var text = artist?.folding(options: options, locale: .current) ?? index[work.id] ?? sources.extraTerms[work.id] ?? work.search
        if scope == .world, let place = work.mapPlace {
          text += " " + place.name.folding(options: options, locale: .current)
        }
        guard keys.allSatisfy({ text.range(of: $0, options: comparison) != nil }) else { continue }
      }
      matches.append(work)
    }
    return matches
  }

  private func ordered(_ works: [Work]) -> [Work] {
    guard timeline, scope != .artists else { return works }
    if case .catalog(let sites) = source, sites.isEmpty, sources == .standard, scope == .all, query.isEmpty,
      discipline == .all
    {
      return CatalogIndex.chronological
    }
    let years = sources.index.years
    func year(_ work: Work) -> Int {
      years[work.id] ?? CatalogIndex.startYear(work.year) ?? Int.max
    }
    return works.sorted { year($0) < year($1) }
  }

  // Run on the concurrent executor, preserving cancellation from SwiftUI's .task.
  @concurrent func results() async throws -> GalleryResults {
    try Task.checkCancellation()
    let works = matches()
    try Task.checkCancellation()
    let list = ordered(works)
    try Task.checkCancellation()
    var result = GalleryResults(works: list)
    if scope == .world {
      result.stops = MapStop.group(list)
    } else if case .catalog(let sites) = source, scope == .movements {
      result.movements = MovementCatalog.summaries(
        index: sources.index, sites: sites, discipline: discipline, query: query)
    } else if case .catalog(let sites) = source, case .movement(let name) = scope, query.isEmpty {
      let cards = MovementCatalog.summaries(index: sources.index, sites: sites, discipline: discipline)
      result.movements = MovementCatalog.related(
        to: name, in: cards, excluding: Set(list.map(\.id)))
      if list.count < 6 {
        result.comparisons = MovementCatalog.comparisons(
          for: list, discipline: discipline, related: result.movements)
      }
      var seen = Set<String>()
      for work in list {
        let artist = work.artist
        if artist != Building.uncredited, ArtistDiscovery.eligible(artist), seen.insert(artist).inserted {
          result.movementArtists.append(artist)
          if result.movementArtists.count == 12 { break }
        }
      }
    } else if scope == .artists {
      var first = [String: Work]()
      for work in list {
        try Task.checkCancellation()
        let name = work.artist
        if first[name] == nil { first[name] = work }
      }
      result.creators = first.keys.sorted().compactMap { first[$0] }
      result.creatorNames = Set(first.keys)
    } else if case .catalog = source, scope == .all, query.count >= 3 {
      var seen = Set<String>()
      for work in list {
        try Task.checkCancellation()
        let name = work.artist
        if seen.insert(name).inserted, name.localizedStandardContains(query),
          ArtistDiscovery.eligible(name)
        {
          result.links.append(name)
          if result.links.count == 6 { break }
        }
      }
    }
    return result
  }
}

struct GalleryResults {
  let works: [Work]
  var stops: [MapStop]?
  var movements = [MovementSummary]()
  var movementArtists = [String]()
  var comparisons = [Work]()
  var creators = [Work]()
  var creatorNames = Set<String>()
  var links = [String]()
}
