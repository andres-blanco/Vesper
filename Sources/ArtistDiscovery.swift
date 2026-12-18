import Foundation

struct ArtistMatch: Decodable, Identifiable, Hashable {
  static let xulSolar = ArtistMatch(
    id: "Q1435414", label: "Xul Solar", description: "Argentine painter (1887–1963)", match: nil)

  let id: String
  let label: String
  let description: String?
  struct Alias: Decodable, Hashable { let text: String }
  let match: Alias?

  var isArtist: Bool {
    let bio = description?.lowercased() ?? ""
    return ArtistDiscovery.entity(id) && !label.isEmpty && !label.contains("|")
      && [
        "painter", "artist", "printmaker", "illustrator", "draughtsman", "draftsman",
        "engraver", "etcher", "lithographer", "calligrapher", "watercolorist", "cartoonist",
      ]
      .contains(where: { bio.contains($0) })
      && ![
        "painting by", "portrait of", "artwork by", "museum", "list of", "martial artist",
        "recording artist", "makeup artist",
      ].contains(where: {
        bio.contains($0)
      })
  }

  static func identify(_ matches: [Self], name: String, bio: String) -> Self? {
    let key = ArtistDiscovery.fold(name)
    let exact = matches.filter {
      ArtistDiscovery.fold($0.label) == key || ArtistDiscovery.fold($0.match?.text ?? "") == key
    }
    if let birth = CatalogIndex.startYear(bio) {
      let dated = exact.filter { $0.description?.contains(String(birth)) == true }
      if dated.count == 1 { return dated[0] }
    }
    return exact.count == 1 ? exact[0] : nil
  }
}

struct ArtistDiscovery {
  enum Source: CaseIterable, Hashable {
    case world, cleveland, met
    var name: String {
      switch self {
      case .world: return "Wikimedia"
      case .cleveland: return "Cleveland"
      case .met: return "The Met"
      }
    }
  }
  struct Batch {
    var works: [Work] = []
    var metRecords: [MetRecord] = []
    var next: Int?
    var artistID: String?
  }
  // A collection page is useful even when the API supplies no reusable image.
  // Keep these links outside Work so they cannot enter the viewer or a slideshow.
  struct MetRecord: Identifiable {
    let id: Int
    let title: String
    let date: String
    var url: URL { URL(string: "https://www.metmuseum.org/art/collection/search/\(id)")! }
  }
  static let pageSize = 40
  static func fold(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
      .filter { $0.isLetter || $0.isNumber }
  }
  static func entity(_ id: String) -> Bool {
    id.first == "Q" && Int(id.dropFirst()).map { $0 > 0 } == true
      && id.dropFirst().allSatisfy(\.isNumber)
  }
  static func eligible(_ name: String) -> Bool {
    let key = name.lowercased()
    return (2...110).contains(name.count) && name.contains(where: \.isLetter)
      && !["anonymous", "unknown", "unidentified", "workshop of ", "school of "]
        .contains(where: { key.hasPrefix($0) })
  }

  private let transport: MuseumImages

  init(fetch: @escaping MuseumImages.Fetch = { try await museumNetwork.data(for: $0) }) {
    transport = MuseumImages { request in
      var request = request
      request.timeoutInterval = 15
      request.setValue(
        "Vesper/1.0 (macOS art viewer; studio.vesper.gallery)", forHTTPHeaderField: "User-Agent")
      return try await fetch(request)
    }
  }

  func request<T: Decodable>(_ endpoint: String, _ params: [String: String]) async throws
    -> T
  {
    try Task.checkCancellation()
    var components = URLComponents(string: endpoint)!
    components.queryItems =
      params.isEmpty
      ? nil
      : params.sorted { $0.key < $1.key }.map {
        URLQueryItem(name: $0.key, value: $0.value)
      }
    components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(
      of: "+", with: "%2B")
    guard let url = components.url else { throw URLError(.badURL) }
    let data = try await transport.metadata(url)
    try Task.checkCancellation()
    return try JSONDecoder().decode(T.self, from: data)
  }

  func artists(_ name: String) async throws -> [ArtistMatch] {
    struct Response: Decodable { let search: [ArtistMatch] }
    guard Self.eligible(name) else { return [] }
    let result: Response = try await request(
      "https://www.wikidata.org/w/api.php",
      [
        "action": "wbsearchentities", "search": name, "language": "en", "limit": "15",
        "format": "json",
      ])
    return result.search.filter(\.isArtist)
  }

  func page(_ source: Source, name: String, bio: String, artistID: String?, offset: Int)
    async throws -> Batch
  {
    if source == .met { return try await met(name, bio: bio, offset: offset) }
    if source == .cleveland { return try await cleveland(name, bio: bio, offset: offset) }
    var id = artistID
    if id == nil {
      let matches = try await artists(name)
      id = ArtistMatch.identify(matches, name: name, bio: bio)?.id
    }
    guard let id, Self.entity(id) else { return Batch() }
    return try await wikimedia(id, name: name, bio: bio, offset: offset)
  }

  struct Wikidata: Decodable {
    struct Value: Decodable { let value: String }
    struct Results: Decodable { let bindings: [[String: Value]] }
    let results: Results
  }
  struct Commons: Decodable {
    struct Field: Decodable { let value: String }
    struct Image: Decodable {
      let url, descriptionurl, mime: String
      let thumburl: String?
      let width, height, size: Int
      let extmetadata: [String: Field]?
    }
    struct Page: Decodable {
      let pageid: Int?
      let title: String
      let imageinfo: [Image]?
    }
    struct Redirect: Decodable { let from, to: String }
    struct Query: Decodable {
      let pages: [Page]
      let redirects: [Redirect]?
      let normalized: [Redirect]?
    }
    let query: Query
  }

  private func wikimedia(_ id: String, name: String, bio: String, offset: Int) async throws -> Batch
  {
    // Page before joining optional, multi-valued metadata. Rank by language coverage,
    // then stable IDs so the next page doesn't start over at the same popular works.
    let query = """
      SELECT ?work ?workLabel ?image ?kindLabel ?collectionLabel ?originLabel ?originPoint ?date ?met WHERE {
        { SELECT ?work ?image ?kind ?links WHERE {
          VALUES ?kind { wd:Q3305213 wd:Q93184 wd:Q11060274 wd:Q18761202 wd:Q18219090
                         wd:Q15123870 wd:Q2647254 wd:Q134194 wd:Q8362 }
          ?work wdt:P170 wd:\(id); wdt:P31 ?kind; wdt:P18 ?image; wikibase:sitelinks ?links .
        } ORDER BY DESC(?links) ?work ?image ?kind LIMIT \(Self.pageSize + 1) OFFSET \(offset) }
        OPTIONAL { ?work wdt:P195 ?collection }
        OPTIONAL { ?work wdt:P1071 ?origin . ?origin wdt:P625 ?originPoint }
        OPTIONAL { ?work wdt:P571 ?date }
        OPTIONAL { ?work wdt:P3634 ?met }
        SERVICE wikibase:label { bd:serviceParam wikibase:language "en,fr,de,es,it,nl,ja,zh,ru,pt" . }
      } ORDER BY DESC(?links) ?work ?image ?kind
      """
    let records: Wikidata = try await request(
      "https://query.wikidata.org/sparql",
      [
        "format": "json", "query": query,
      ])
    var seen = Set<String>()
    let rows = records.results.bindings.filter { row in
      seen.insert(
        ["work", "image", "kindLabel"].compactMap { row[$0]?.value }.joined(separator: "|")
      ).inserted
    }
    var batch = Batch(next: rows.count > Self.pageSize ? offset + Self.pageSize : nil, artistID: id)
    batch.works = try await paintings(rows, artist: name, bio: bio)
    return batch
  }

  // A painter's birthplace alone doesn't connect a particular canvas to this
  // street. Ask for works depicting the place or one of its identified sites.
  func paintings(depicting route: SiteRoute) async throws -> [Work] {
    let ids =
      ([route.id]
      + route.buildingIDs.compactMap { id in
        id.hasPrefix("site-") ? String(id.dropFirst(5)) : nil
      }).filter(Self.entity)
    guard !ids.isEmpty else { return [] }
    let values = ids.prefix(41).map { "wd:" + $0 }.joined(separator: " ")
    let query = """
      SELECT ?work ?workLabel ?image ?artistLabel ?placeLabel ?kindLabel ?collectionLabel ?originLabel ?originPoint ?date WHERE {
        { SELECT DISTINCT ?work ?image ?artist ?place ?kind ?links WHERE {
          VALUES ?place { \(values) }
          VALUES ?kind { wd:Q3305213 wd:Q93184 wd:Q11060274 }
          ?work wdt:P180 ?place; wdt:P31 ?kind; wdt:P170 ?artist; wdt:P18 ?image; wikibase:sitelinks ?links .
        } ORDER BY DESC(?links) ?work LIMIT 24 }
        OPTIONAL { ?work wdt:P195 ?collection }
        OPTIONAL { ?work wdt:P1071 ?origin . ?origin wdt:P625 ?originPoint }
        OPTIONAL { ?work wdt:P571 ?date }
        SERVICE wikibase:label { bd:serviceParam wikibase:language "en,es,fr,de,it,nl,ja,zh,pt" . }
      } ORDER BY DESC(?links) ?work LIMIT 40
      """
    let result: Wikidata = try await request(
      "https://query.wikidata.org/sparql", ["query": query, "format": "json"])
    var seen = Set<String>()
    let rows = result.results.bindings.filter { row in
      guard let artist = row["artistLabel"]?.value, Self.eligible(artist), !Self.entity(artist),
        let place = row["placeLabel"]?.value, !Self.entity(place),
        let work = row["work"]?.value
      else { return false }
      return seen.insert(work).inserted
    }
    return try await paintings(rows, artist: nil, bio: "")
  }

  func paintings(_ rows: [[String: Wikidata.Value]], artist: String?, bio: String, movement: String? = nil)
    async throws -> [Work]
  {
    var works = [Work]()
    let candidates = rows.prefix(Self.pageSize).compactMap {
      row -> (String, [String: Wikidata.Value])? in
      guard
        let image = row["image"]?.value.components(separatedBy: "FilePath/").last?
          .removingPercentEncoding,
        !image.contains("|"),
        ["jpg", "jpeg", "png", "webp"].contains((image as NSString).pathExtension.lowercased()),
        !CatalogExclusions.ids.contains(row["met"]?.value ?? ""),
        Catalog.records[row["met"]?.value ?? ""] == nil
      else { return nil }
      return ("File:" + image.replacingOccurrences(of: "_", with: " "), row)
    }
    guard !candidates.isEmpty else { return [] }
    let response: Commons = try await request(
      "https://commons.wikimedia.org/w/api.php",
      [
        "action": "query", "format": "json", "formatversion": "2", "redirects": "1",
        "titles": candidates.map(\.0).joined(separator: "|"), "prop": "imageinfo",
        "iiprop": "url|size|mime|extmetadata",
        "iiextmetadatafilter": "LicenseShortName|Copyrighted",
        "iiurlwidth": "500", "iiurlheight": "750",
      ])
    var images = [String: Commons.Image]()
    for page in response.query.pages { images[page.title] = page.imageinfo?.first }
    for redirect in (response.query.redirects ?? []) + (response.query.normalized ?? []) {
      images[redirect.from] = images[redirect.to]
    }
    for (file, row) in candidates {
      guard let image = images[file],
        let license = image.extmetadata?["LicenseShortName"]?.value,
        license == "CC0"
          || (license == "Public domain" && image.extmetadata?["Copyrighted"]?.value != "True"),
        ["image/jpeg", "image/png", "image/webp"].contains(image.mime),
        image.size > 0, image.size <= 50 << 20,
        let preview = image.thumburl,
        let qid = row["work"]?.value.split(separator: "/").last.map(String.init),
        Self.entity(qid), let title = row["workLabel"]?.value, title != qid
      else { continue }
      let collection = row["collectionLabel"]?.value ?? ""
      let year = row["date"]?.value.prefix(4).description ?? ""
      guard let name = artist ?? row["artistLabel"]?.value else { continue }
      let subject = row["placeLabel"].map { "|Depicts " + $0.value } ?? ""
      let work = Work.discovery(
        id: "wd-" + qid, title: title, artist: name, bio: bio, year: year,
        medium: row["kindLabel"]?.value ?? "", size: "",
        museum: collection.isEmpty || Self.entity(collection) ? "Wikimedia Commons" : collection,
        tags: "Wikimedia Commons|" + license + subject + (movement.map { "|" + $0 } ?? ""), original: image.url,
        source: image.descriptionurl,
        preview: preview, width: image.width, height: image.height)
      if var work {
        if let name = row["originLabel"]?.value, !Self.entity(name) {
          work.creationPlace = MapPlace.wikidata(row["originPoint"]?.value, name: name, scale: .locality)
        }
        works.append(work)
      }
    }
    return works
  }

  // The Met returns IDs only. Skip local records before spending any requests
  // on object details and cap this source independently of bulk providers.
  private func met(_ name: String, bio: String, offset: Int) async throws -> Batch {
    struct Search: Decodable {
      let total: Int
      let objectIDs: [Int]?
    }
    struct Object: Decodable {
      let objectID: Int
      let isPublicDomain: Bool
      let artistDisplayName, artistPrefix, artistSuffix, objectName, title: String?
      let primaryImage, primaryImageSmall, objectDate, medium, dimensions: String?
    }
    let root = "https://collectionapi.metmuseum.org/public/collection/"
    let search: Search = try await request(
      root + "v1.1/search",
      [
        "artistOrCulture": "true", "hasImages": "true", "q": name, "limit": "100",
        "offset": String(offset),
      ])
    var batch = Batch()
    var checked = 0
    var cursor = offset
    for objectID in search.objectIDs ?? [] {
      let id = String(objectID)
      cursor += 1
      if Catalog.records[id] != nil || CatalogExclusions.ids.contains(id) { continue }
      checked += 1
      let item: Object = try await request(root + "v1/objects/" + id, [:])
      if item.objectID == objectID, objectID > 0,
        Self.fold(item.artistDisplayName ?? "") == Self.fold(name),
        (item.artistPrefix ?? "").isEmpty, (item.artistSuffix ?? "").isEmpty,
        [
          "Painting", "Drawing", "Print", "Watercolor", "Pastel", "Miniature", "Calligraphy",
          "Woodblock print",
        ]
        .contains(item.objectName ?? ""),
        let title = item.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      {
        let record = MetRecord(id: objectID, title: title, date: item.objectDate ?? "")
        if item.isPublicDomain, let original = item.primaryImage, !original.isEmpty,
          let small = item.primaryImageSmall, !small.isEmpty
        {
          let work = Work(row: [
            id, title, name, record.date, item.medium ?? "", item.dimensions ?? "",
            "The Metropolitan Museum of Art", "Public domain", bio, original,
            record.url.absoluteString, small, "1.17",
          ])
          if work.validDiscovery { batch.works.append(work) }
        } else {
          batch.metRecords.append(record)
        }
      }
      if checked == 6 { break }
    }
    if cursor > offset && cursor < search.total { batch.next = cursor }
    return batch
  }

  private struct Cleveland: Decodable {
    struct Info: Decodable { let total: Int }
    struct Creator: Decodable { let description, role, qualifier: String? }
    struct Image: Decodable { let url, width, height: String? }
    struct Images: Decodable { let web, print: Image? }
    struct Item: Decodable {
      let id: Int
      let title, creation_date, technique, type, measurements, url, share_license_status: String?
      let creators: [Creator]?
      let images: Images?
    }
    let info: Info
    let data: [Item]
  }

  private func cleveland(_ name: String, bio: String, offset: Int) async throws -> Batch {
    let result: Cleveland = try await request(
      "https://openaccess-api.clevelandart.org/api/artworks/",
      [
        "artists": name, "cc0": "1", "has_image": "1", "limit": String(Self.pageSize),
        "skip": String(offset),
        "fields":
          "id,title,creators,images,type,technique,share_license_status,url,creation_date,measurements",
      ])
    let works = result.data.compactMap { item -> Work? in
      guard item.share_license_status == "CC0", Catalog.records["cma-\(item.id)"] == nil,
        ["Painting", "Drawing", "Print", "Calligraphy", "Watercolor", "Miniature"].contains(
          item.type ?? ""),
        item.creators?.contains(where: {
          $0.role == "artist" && ($0.qualifier ?? "").isEmpty
            && Self.fold(($0.description ?? "").components(separatedBy: " (")[0]) == Self.fold(name)
        }) == true,
        let title = item.title, let source = item.url, let preview = item.images?.web?.url,
        let full = item.images?.print, let original = full.url,
        let width = Int(full.width ?? ""), let height = Int(full.height ?? "")
      else { return nil }
      return Work.discovery(
        id: "cma-\(item.id)", title: title, artist: name, bio: bio,
        year: item.creation_date ?? "", medium: item.technique ?? "", size: item.measurements ?? "",
        museum: "Cleveland Museum of Art", tags: "CC0", original: original, source: source,
        preview: preview, width: width, height: height)
    }
    return Batch(
      works: works, next: offset + Self.pageSize < result.info.total ? offset + Self.pageSize : nil)
  }
}
