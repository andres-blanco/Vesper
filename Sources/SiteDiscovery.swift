import Foundation

struct SiteSubject: Identifiable, Codable, Hashable {
  enum Kind: String, Codable { case architect, area, landmark }
  let id, name, detail: String
  let alias: String?
  let kind: Kind

  init?(_ match: ArtistMatch) {
    guard ArtistDiscovery.entity(match.id), let detail = match.description,
      !match.label.isEmpty, !match.label.contains("|"), match.label.count <= 140
    else { return nil }
    let description = detail.lowercased().components(separatedBy: " in ")[0]
    let words = Set(description.split { !$0.isLetter }.map(String.init))
    if !words.isDisjoint(with: [
      "painting", "song", "album", "game", "novel",
      "disambiguation", "fictional", "surname", "category", "photograph", "sculpture",
    ]) {
      return nil
    }
    if words.contains("architect") || words.contains("architects")
      || description.contains("architecture firm") || description.contains("architectural firm")
    {
      kind = .architect
    } else if Self.isSite(description) {
      kind = .landmark
    } else if !words.isDisjoint(with: [
      "neighborhood", "neighbourhood", "barrio", "district",
      "city", "town", "borough", "village", "suburb", "quarter", "municipality", "province",
      "settlement", "capital", "commune", "locality", "arrondissement", "county", "region",
      "island",
    ]) {
      kind = .area
    } else {
      return nil
    }
    id = match.id
    name = match.label
    alias = match.match?.text
    self.detail = detail
  }

  static func isSite(_ type: String) -> Bool {
    let words = Set(type.lowercased().split { !$0.isLetter }.map(String.init))
    return !words.isDisjoint(with: [
      "building", "museum", "station", "stadium", "venue", "street",
      "bridge", "center", "centre", "square", "plaza", "park", "tunnel", "cathedral", "castle",
      "church", "theatre", "theater", "hotel", "temple", "mosque", "palace", "hospital", "monument",
      "landmark", "mall", "market", "lighthouse", "library", "skyscraper", "tower", "house",
      "villa",
      "hall", "cemetery", "memorial", "fountain", "avenue", "port", "factory", "synagogue",
      "basilica", "chapel", "garden", "complex", "school", "fortress", "ruins", "site", "barracks",
    ])
  }

  var isCapital: Bool {
    kind == .area && detail.lowercased().split { !$0.isLetter }.contains("capital")
  }

  // Search order can change. Prefer a capital over a smaller homonymous
  // settlement only if the reader hasn't qualified the location.
  static func preferred(_ matches: [SiteSubject], for name: String) -> SiteSubject? {
    let exact = matches.filter { $0.matches(name) }
    guard let first = exact.first, first.kind == .area, !name.contains(",") else {
      return exact.first
    }
    return exact.first {
      $0.isCapital && ArtistDiscovery.fold($0.name) == ArtistDiscovery.fold(name)
    } ?? first
  }

  func matches(_ text: String) -> Bool {
    let parts = text.components(separatedBy: ",")
    let key = ArtistDiscovery.fold(parts[0])
    guard !key.isEmpty,
      parts.dropFirst().allSatisfy({
        ArtistDiscovery.fold(detail).contains(ArtistDiscovery.fold($0))
      })
    else { return false }
    if key == ArtistDiscovery.fold(name) || key == ArtistDiscovery.fold(alias ?? "") { return true }
    return kind == .architect
      && name.split(separator: " ").last.map { ArtistDiscovery.fold(String($0)) } == key
  }
}

extension Photograph {
  // Reject arbitrary URLs both at discovery time and when restoring user data.
  var isValidOnline: Bool {
    func allowed(_ url: URL, _ hosts: Set<String>) -> Bool {
      url.scheme == "https" && hosts.contains(url.host ?? "") && url.port == nil
        && url.user == nil && url.password == nil && url.query == nil && url.fragment == nil
    }
    guard page > 0, (0.15...7).contains(ratio), (1...220).contains(credit.count),
      allowed(original, ["upload.wikimedia.org"]),
      allowed(preview, ["thumb.wikimedia.org", "upload.wikimedia.org"]),
      allowed(source, ["commons.wikimedia.org"]), allowed(terms, ["creativecommons.org"]),
      original.path.hasPrefix("/wikipedia/commons/"),
      preview.path.hasPrefix("/wikipedia/commons/thumb/"),
      source.path.hasPrefix("/wiki/File:"), preview != original,
      ["jpg", "jpeg", "png", "webp"].contains(original.pathExtension.lowercased())
    else { return false }
    if license == "CC0" { return terms.path.hasPrefix("/publicdomain/zero/1.0") }
    if license == "Public domain" { return terms.path.hasPrefix("/publicdomain/mark/1.0") }
    let parts = license.split(separator: " ")
    guard parts.count == 3, parts[0] == "CC", ["BY", "BY-SA"].contains(parts[1]),
      ["1.0", "2.0", "2.5", "3.0", "4.0"].contains(parts[2])
    else { return false }
    return (terms.path + "/").hasPrefix("/licenses/\(parts[1].lowercased())/\(parts[2])/")
  }
}

extension Building {
  static let uncredited = "Architect unknown"
  var isValidSite: Bool {
    isOnline && ArtistDiscovery.entity(String(id.dropFirst(5))) && !title.isEmpty
      && (1...5).contains(views.count) && Set(views.map(\.page)).count == views.count
      && views.allSatisfy { $0.isValidOnline && Architecture.photos[$0.id] == nil }
  }
}

extension ArtistDiscovery {
  func siteSubjects(_ name: String) async throws -> [SiteSubject] {
    struct Response: Decodable { let search: [ArtistMatch] }
    guard Self.eligible(name) else { return [] }
    let result: Response = try await request(
      "https://www.wikidata.org/w/api.php",
      [
        "action": "wbsearchentities", "search": name.components(separatedBy: ",")[0],
        "language": "en", "limit": "30", "format": "json",
      ])
    let matches = result.search.compactMap(SiteSubject.init)
    return name.contains(",") ? matches.filter { $0.matches(name) } : matches
  }

  private struct SiteRow {
    let location: MapPlace?
    let id, file, title, kind, architect, date, city, country, style: String
    init?(_ row: [String: Wikidata.Value], subject: SiteSubject) {
      func value(_ key: String) -> String {
        guard let s = row[key]?.value, !ArtistDiscovery.entity(s) else { return "" }
        return String(s.prefix(180)).replacingOccurrences(of: "|", with: " ")
      }
      guard let q = row["work"]?.value.split(separator: "/").last.map(String.init),
        ArtistDiscovery.entity(q),
        let path = row["image"]?.value.components(separatedBy: "FilePath/").last?
          .removingPercentEncoding,
        !path.contains("|"), !path.contains("#"), !path.contains("\n"),
        ["jpg", "jpeg", "png", "webp"].contains((path as NSString).pathExtension.lowercased()),
        !value("workLabel").isEmpty
      else { return nil }
      kind = value("kindLabel")
      if subject.kind == .area && !SiteSubject.isSite(kind) { return nil }
      id = "site-" + q
      file = "File:" + path.replacingOccurrences(of: "_", with: " ")
      title = value("workLabel")
      let designer = value("architectLabel")
      architect =
        subject.kind == .architect
        ? subject.name : (designer.isEmpty ? Building.uncredited : designer)
      let year = value("date").prefix(4)
      date = year.count == 4 && year.allSatisfy(\.isNumber) ? String(year) : ""
      let town = value("cityLabel")
      city = subject.kind == .area ? subject.name : town
      country = value("countryLabel")
      style = value("styleLabel")
      location = MapPlace.wikidata(row["point"]?.value, name: title, scale: .site)
    }
  }

  // Retrieve only works explicitly credited to the architect or located in
  // the selected area. A landmark lookup selects the entity's own photographs.
  func sites(for subject: SiteSubject) async throws -> [Building] {
    guard Self.entity(subject.id) else { return [] }
    let constraint: String
    switch subject.kind {
    case .architect: constraint = "?work wdt:P84 wd:\(subject.id) ."
    case .area: constraint = "?work (wdt:P131|wdt:P276) wd:\(subject.id) ."
    case .landmark: constraint = "VALUES ?work { wd:\(subject.id) }"
    }
    let query = """
      SELECT ?work ?workLabel ?image ?kindLabel ?architectLabel ?cityLabel ?countryLabel ?styleLabel ?date ?point WHERE {
        { SELECT DISTINCT ?work ?image ?links WHERE {
          \(constraint)
          ?work wdt:P18 ?image ; wikibase:sitelinks ?links .
        } ORDER BY DESC(?links) ?work ?image LIMIT 90 }
        OPTIONAL { ?work wdt:P625 ?point }
        OPTIONAL { ?work wdt:P31 ?kind }
        OPTIONAL { ?work wdt:P84 ?architect }
        OPTIONAL { ?work wdt:P131 ?city }
        OPTIONAL { ?work wdt:P17 ?country }
        OPTIONAL { ?work wdt:P149 ?style }
        OPTIONAL { ?work wdt:P571 ?date }
        SERVICE wikibase:label { bd:serviceParam wikibase:language "en,es,fr,de,it,nl,ja,zh,pt" . }
      } ORDER BY DESC(?links) ?work ?image LIMIT 350
      """
    let records: Wikidata = try await request(
      "https://query.wikidata.org/sparql", ["query": query, "format": "json"])
    var files = Set<String>()
    var ids = Set<String>()
    let rows = records.results.bindings.compactMap { SiteRow($0, subject: subject) }
      .filter { files.insert($0.file).inserted }
    // Give distinct buildings the first slots in the Commons batch.
    let primary = rows.filter { ids.insert($0.id).inserted }
    let chosen = Set(primary.map(\.file))
    let selection = Array((primary + rows.filter { !chosen.contains($0.file) }).prefix(40))
    guard !selection.isEmpty else { return [] }
    var images = [String: Photograph]()
    // Bound URL lengths as well as the number of titles per request.
    var batch = [String]()
    var length = 0
    for row in selection {
      let cost = row.file.utf8.count * 3
      if length + cost > 4800 && !batch.isEmpty {
        images.merge(try await sitePhotos(batch)) { first, _ in first }
        batch = []
        length = 0
      }
      batch.append(row.file)
      length += cost
    }
    if !batch.isEmpty { images.merge(try await sitePhotos(batch)) { first, _ in first } }
    var seen = Set<Int>()
    return primary.compactMap { site in
      let views = selection.filter { $0.id == site.id }.compactMap { images[$0.file] }
        .filter { seen.insert($0.page).inserted }.prefix(5)
      guard !views.isEmpty else { return nil }
      let building = Building(
        id: site.id, title: site.title, architect: site.architect, date: site.date,
        city: site.city, country: site.country, style: site.style,
        use: site.kind.isEmpty ? "Architecture" : site.kind,
        observation:
          "Find an edge, opening or change of material. What does it tell you about how people approach this place?",
        views: Array(views), location: site.location)
      return building.isValidSite ? building : nil
    }
  }

  private func sitePhotos(_ titles: [String]) async throws -> [String: Photograph] {
    let response: Commons = try await request(
      "https://commons.wikimedia.org/w/api.php",
      [
        "action": "query", "format": "json", "formatversion": "2", "redirects": "1",
        "titles": titles.joined(separator: "|"), "prop": "imageinfo",
        "iiprop": "url|size|mime|extmetadata",
        "iiextmetadatafilter":
          "LicenseShortName|LicenseUrl|Artist|Attribution|Restrictions|Copyrighted",
        "iiurlwidth": "960", "iiurlheight": "1280",
      ])
    var result = [String: Photograph]()
    func url(_ path: String?) -> URL? {
      guard let path, var c = URLComponents(string: path) else { return nil }
      if c.scheme == "http" { c.scheme = "https" }
      c.query = nil
      return c.url
    }
    for page in response.query.pages {
      guard let number = page.pageid, let info = page.imageinfo?.first,
        ["image/jpeg", "image/png", "image/webp"].contains(info.mime),
        (1...50 << 20).contains(info.size),
        min(info.width, info.height) >= 460, max(info.width, info.height) <= 30000,
        info.width * info.height <= 120_000_000,
        let meta = info.extmetadata, (meta["Restrictions"]?.value ?? "").isEmpty,
        let license = meta["LicenseShortName"]?.value, let original = url(info.url),
        let preview = url(info.thumburl), let source = url(info.descriptionurl)
      else { continue }
      var terms = meta["LicenseUrl"]?.value
      if license == "Public domain" {
        guard meta["Copyrighted"]?.value != "True" else { continue }
        terms = "https://creativecommons.org/publicdomain/mark/1.0/"
      }
      guard let termsURL = url(terms) else { continue }
      let credit =
        [meta["Attribution"]?.value, meta["Artist"]?.value].compactMap { $0 }
        .map {
          $0.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }.first { !$0.isEmpty } ?? ""
      let label = String(
        (String(page.title.dropFirst(5)) as NSString).deletingPathExtension.prefix(100))
      let photo = Photograph(
        page: number, label: label, credit: credit, license: license, terms: termsURL,
        source: source, preview: preview, original: original,
        ratio: Double(info.width) / Double(info.height))
      if photo.isValidOnline && Architecture.photos[photo.id] == nil,
        !CatalogExclusions.ids.contains(photo.id), !CatalogExclusions.excludes(photo.original) {
        result[page.title] = photo
      }
    }
    for mapping in (response.query.redirects ?? []) + (response.query.normalized ?? []) {
      result[mapping.from] = result[mapping.to]
    }
    return result
  }
}
