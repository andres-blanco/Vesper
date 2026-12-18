import Foundation

// The image credit for a mural photograph is independent of the painter.
struct PlaceCollection: Decodable {
  struct Picture: Decodable {
    let id, title, artist, year, medium, museum, note, place: String
    let image: Photograph
    var work: Work {
      Work(row: [
        id, title, artist, year, medium, "", museum,
        place + "|" + image.license,
        note, image.original.absoluteString, image.source.absoluteString,
        image.preview.absoluteString, String(image.ratio),
      ])
    }
  }
  let sites: [Building]
  let pictures: [Picture]
  static let data: PlaceCollection = {
    let url = resources.appendingPathComponent("places.json")
    return try! JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
  }()
  static let byID = Dictionary(uniqueKeysWithValues: data.pictures.map { ($0.id, $0) })
}

extension Work {
  var imageCredit: Photograph? { photo ?? PlaceCollection.byID[id]?.image }
}

// Extract only a place from an explicit two-discipline request. "Light in
// painting and architecture" still belongs to the general topic selector.
struct PlacePrompt {
  let name: String

  init?(_ text: String) {
    guard text.count <= 180 else { return nil }
    let normalized = text.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: .current
    )
    .replacingOccurrences(of: #"[.:!?;–—]+"#, with: " ", options: .regularExpression)
    .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    let architecture = #"(?:architecture|buildings?|landmarks?|arquitectura|edificios?)"#
    let painting =
      #"(?:painters?|paintors?|paintings?|artists?|art|pintores|pinturas?|artistas?|arte)"#
    let join = #"\s+(?:(?:and|with|&|y|e|con|\+)\s+)?(?:(?:its|local|sus|the)\s+)*"#
    let both = "(?:\(architecture)\(join)\(painting)|\(painting)\(join)\(architecture))"
    let prefix =
      #"^(?:(?:show me|take me through|tell me about|a tour of|explore|the|mostrame|quiero ver)\s+)*"#
    let input = normalized.replacingOccurrences(of: prefix, with: "", options: .regularExpression)
    let patterns = [
      #"^(.+?)(?:'s|’s)?\s+("# + both + ")$",
      #"^(?:la |los |las )?"# + both + #"\s+(?:(?:in|of|from|around|de|en)\s+)?(.+)$"#,
      "^" + architecture + #"\s+(?:in|of|en|de)\s+(.+?)\s+(?:and|with|y|con)\s+(?:its |sus )?"#
        + painting + "$",
    ]
    for pattern in patterns {
      let range = NSRange(input.startIndex..., in: input)
      guard
        let match = try? NSRegularExpression(pattern: pattern).firstMatch(in: input, range: range),
        let span = Range(match.range(at: 1), in: input),
        let place = SiteSubject.nameCandidate(
          String(input[span]).trimmingCharacters(in: CharacterSet(charactersIn: " ,")))
      else { continue }
      name = place
      return
    }
    return nil
  }
}

extension Guide {
  func mixedCandidates(_ request: PlacePrompt, library: Library) async throws -> [Work] {
    let name = request.name
    guard let sites = try await namedSites(name, library: library),
      let route = library.matchingRoute(name)
    else {
      throw Problem.reason(
        "Couldn’t identify “\(name)” as a place. Try a city or neighborhood name.")
    }
    courseStatus = "Finding paintings of \(route.name) and its landmarks…"
    // A bare title like “Venice” can't tell a California neighborhood from
    // the Italian city. For a qualified search require the stated location.
    let local = await Catalog.paintingsOf(name.contains(",") ? name : route.name)
    var pictures = [Work]()
    do {
      let discovered = try await library.artistDiscovery.paintings(depicting: route)
      pictures = discovered.map { library.record($0.id) ?? $0 }
    } catch {
      try Task.checkCancellation()
      if local.isEmpty {
        throw Problem.reason(
          "Found sites in \(route.name), but the painting lookup failed. Please try again.")
      }
    }
    try Task.checkCancellation()
    // Prefer a documented depiction to a weaker title match.
    if pictures.isEmpty { pictures = local }
    guard !pictures.isEmpty else {
      throw Problem.reason(
        "Found sites in \(route.name), but no open artworks depicting them. Try the place name alone for an architecture tour."
      )
    }
    return sites + pictures
  }
}

extension Catalog {
  static func paintingsOf(_ place: String) async -> [Work] {
    let key = place.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    let words = key.split { !$0.isLetter && !$0.isNumber }
    guard !words.isEmpty else { return [] }
    let phrase = " " + words.joined(separator: " ") + " "
    return Array(
      all.lazy.filter { work in
        guard work.building == nil else { return false }
        let title = work.title.folding(
          options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return (" " + title.split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " ")
          .contains(phrase)
      }.prefix(24))
  }
}
