import Foundation

struct SiteRoute: Codable, Identifiable {
  let subject: SiteSubject
  let buildingIDs: [String]
  var id: String { subject.id }
  var name: String { subject.name }
}

// Keep the downloaded metadata separate from the read-only bundled index.
// Work and gallery IDs remain valid when a search is repeated or the app restarts.
struct SiteIndex {
  var byID = [String: Building]()
  var covers = [Work]()
  var index = CatalogIndex([])
}

extension Library {
  var buildings: [Work] { sites.covers + Architecture.covers }
  func siteCover(_ id: String) -> Work? { sites.byID[id]?.cover ?? Architecture.byID[id]?.cover }
  func routeWorks(_ id: String) -> [Work] {
    (archive.routes?.first { $0.id == id }?.buildingIDs ?? []).compactMap(siteCover)
  }
  func restoreSites() {
    var index = SiteIndex()
    var seen = Set<String>()
    for building in archive.sites ?? [] where building.isValidSite {
      guard index.byID[building.id] == nil, building.views.allSatisfy({ !seen.contains($0.id) })
      else { continue }
      index.byID[building.id] = building
      if Architecture.byID[building.id] == nil { index.covers.append(building.cover) }
      for work in building.works {
        seen.insert(work.id)
        catalog[work.id] = work
      }
    }
    index.index = CatalogIndex(index.covers)
    sites = index
  }

  @discardableResult
  func keepSites(_ found: [Building], for subject: SiteSubject) throws -> [Work] {
    var ids = [String]()
    var additions = [Building]()
    var used = Set<String>()
    for building in found where building.isValidSite && used.insert(building.id).inserted {
      if sites.byID[building.id] == nil && Architecture.byID[building.id] == nil {
        guard building.views.allSatisfy({ catalog[$0.id] == nil }) else { continue }
        additions.append(building)
      }
      ids.append(building.id)
    }
    guard !ids.isEmpty else {
      throw Problem.reason(
        "No usable open photographs found for \(subject.name). Try a nearby place or another name.")
    }
    let old = archive.routes ?? []
    archive.sites = additions + (archive.sites ?? [])
    let route = SiteRoute(subject: subject, buildingIDs: ids)
    archive.routes = [route] + old.filter { $0.id != route.id }
    restoreSites()
    write()
    return routeWorks(subject.id)
  }

  func discoverSites(_ subject: SiteSubject) async throws -> [Work] {
    let found = try await artistDiscovery.sites(for: subject)
    try Task.checkCancellation()
    return try keepSites(found, for: subject)
  }

  func showSites(_ subject: SiteSubject) {
    browse(.route(subject.id, subject.name))
  }
}

extension SiteSubject {
  // Only send a short name candidate to Wikidata, never guide preferences,
  // previous questions or a long free-form lesson request.
  static func nameCandidate(_ prompt: String) -> String? {
    let input = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    guard input.count <= 150 else { return nil }
    let prefix =
      #"(?i)^(?:(?:show me|tell me about|teach me about|learn about|take me (?:to|through)|explore|visit|discover|a tour (?:of|in)|tour (?:of|in)|obras de|lugares de|edificios de|edificios en|el barrio de|barrio de|un recorrido por|recorrido por|arquitectura de|arquitectura en|the architecture of|architecture in|architecture of|buildings by|buildings in|landmarks in|iconic places in|works by|the work of|architect|arquitecto)\s+)+"#
    let name = input.replacingOccurrences(of: prefix, with: "", options: .regularExpression)
      .replacingOccurrences(
        of: #"(?i)\s+(?:architecture|buildings|neighborhood|landmarks)$"#, with: "",
        options: .regularExpression
      )
      .trimmingCharacters(in: CharacterSet(charactersIn: " .?!"))
    let words = name.lowercased().split(whereSeparator: \.isWhitespace)
    let common: Set<Substring> = [
      "art", "history", "movement", "movements", "architecture", "buildings", "painting",
      "paintings", "artists", "and", "in", "by", "how", "what", "why", "from", "about",
      "tour", "my", "me", "i", "you", "please", "on", "to", "use", "with", "for", "a", "light",
      "geometry", "landscapes", "portraits", "impressionism", "surrealism", "modernism", "cubism",
      "baroque", "color", "bauhaus", "abstract", "show", "quiero", "una", "sobre", "y", "en",
      "arte",
    ]
    guard !["of", "de"].contains(words.first ?? ""), name.count <= 70,
      (1...6).contains(words.count),
      name.components(separatedBy: ",").count <= 3, !name.contains(where: \.isNewline),
      !words.contains(where: common.contains),
      name.allSatisfy({ $0.isLetter || $0.isWhitespace || ",-.’'".contains($0) }),
      ArtistDiscovery.eligible(name)
    else { return nil }
    return name
  }
}

extension Library {
  func matchingRoute(_ name: String) -> SiteRoute? {
    let routes = archive.routes ?? []
    guard let match = SiteSubject.preferred(routes.map(\.subject), for: name) else { return nil }
    return routes.first { $0.id == match.id }
  }
}

extension Guide {
  // Also used by tests with a stub transport. Named routes are intentionally
  // repeatable even after a user's first visit or a previously saved tour.
  func namedSites(_ name: String, library: Library) async throws -> [Work]? {
    if let route = library.matchingRoute(name) {
      let cached = library.routeWorks(route.id)
      if !cached.isEmpty { return cached }
    }
    courseStatus = "Looking up “\(name)” on Wikidata…"
    let matches = try await library.artistDiscovery.siteSubjects(name)
    try Task.checkCancellation()
    let exact = matches.filter { $0.matches(name) }
    guard let chosen = SiteSubject.preferred(exact, for: name) else { return nil }
    if chosen.kind == .architect, exact.filter({ $0.kind == .architect }).count > 1,
      ArtistDiscovery.fold(name) != ArtistDiscovery.fold(chosen.name)
    {
      throw Problem.reason(
        "Several architects match “\(name)”. Enter a full name or choose one in Explore.")
    }
    courseStatus = "Finding open images for \(chosen.name) · \(chosen.detail)…"
    return try await library.discoverSites(chosen)
  }
}
