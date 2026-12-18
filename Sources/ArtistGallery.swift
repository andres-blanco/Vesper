import Foundation

extension Work {
  var wikimedia: Bool { id.hasPrefix("wd-") || id.hasPrefix("commons-") }

  private static func address(_ text: String, hosts: [String]) -> String? {
    guard var url = URLComponents(string: text), url.scheme == "https",
      url.user == nil, url.password == nil, url.port == nil, hosts.contains(url.host ?? "")
    else { return nil }
    url.query = nil
    return url.string
  }

  var validDiscovery: Bool {
    guard row.count == 13, let ratio = Double(row[12]), (0.15...7).contains(ratio) else {
      return false
    }
    guard !CatalogExclusions.ids.contains(id), !CatalogExclusions.excludes(originalURL) else { return false }
    if id.hasPrefix("commons-") { return PlaceCollection.byID[id]?.work == self }
    let hosts: [String]
    let pages: [String]
    if wikimedia, ArtistDiscovery.entity(String(id.dropFirst(3))) {
      hosts = ["upload.wikimedia.org", "thumb.wikimedia.org"]
      pages = ["commons.wikimedia.org"]
    } else if id.hasPrefix("cma-"), Int(id.dropFirst(4)) != nil {
      hosts = ["openaccess-cdn.clevelandart.org"]
      pages = ["clevelandart.org", "www.clevelandart.org"]
    } else if Int(id) != nil {
      hosts = ["images.metmuseum.org"]
      pages = ["www.metmuseum.org"]
    } else {
      return false
    }
    return Self.address(row[9], hosts: hosts) != nil && Self.address(row[11], hosts: hosts) != nil
      && Self.address(row[10], hosts: pages) != nil && row[9] != row[11]
  }

  static func discovery(
    id: String, title: String, artist: String, bio: String, year: String,
    medium: String, size: String, museum: String, tags: String, original: String, source: String,
    preview: String, width: Int, height: Int
  ) -> Work? {
    guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      min(width, height) >= 300, max(width, height) >= 800, max(width, height) <= 30000,
      width * height <= 120_000_000
    else { return nil }
    let hosts = ["upload.wikimedia.org", "thumb.wikimedia.org", "openaccess-cdn.clevelandart.org"]
    guard let full = address(original, hosts: hosts), let small = address(preview, hosts: hosts)
    else { return nil }
    let work = Work(row: [
      id, title, artist, year, medium, size, museum, tags, bio, full, source, small,
      String(Double(width) / Double(height)),
    ])
    return work.validDiscovery ? work : nil
  }
}

struct ArtistGallery {
  typealias Source = ArtistDiscovery.Source
  let name: String
  let bio: String
  var artistID: String?
  var works = [Work]()
  private(set) var metRecords = [ArtistDiscovery.MetRecord]()
  var offsets = [Source: Int]()
  var failed = Set<Source>()
  var loading = false
  private var ids = Set<String>()
  private var images = Set<String>()
  private var titles = Set<String>()

  init(name: String, match: ArtistMatch?, local: [Work]) {
    self.name = name
    let identity = match ?? (name == ArtistMatch.xulSolar.label ? .xulSolar : nil)
    bio = identity?.description ?? local.first(where: { !$0.bio.isEmpty })?.bio ?? ""
    artistID = identity?.id
    for source in Source.allCases { offsets[source] = 0 }
    append(local)
  }

  private mutating func append(_ incoming: [Work]) {
    for work in incoming {
      let image = work.originalURL?.path
      let title = ArtistDiscovery.fold(work.title)
      // Keep distinct studies and versions with the same title in different collections.
      let key = [
        title, ArtistDiscovery.fold(work.museum), String(CatalogIndex.startYear(work.year) ?? 0),
      ].joined(separator: "|")
      let duplicate =
        !ids.insert(work.id).inserted || image.map(images.contains) == true
        || (titles.contains(key) && title != "untitled")
      if let image { images.insert(image) }
      titles.insert(key)
      // Never collapse two works already present in the bundled catalog.
      if !duplicate || work.fromSourceFile || Catalog.records[work.id] != nil { works.append(work) }
    }
  }

  mutating func merge(_ batch: ArtistDiscovery.Batch?, from source: Source) {
    guard let batch else {
      failed.insert(source)
      return
    }
    failed.remove(source)
    if let id = batch.artistID { artistID = id }
    offsets[source] = batch.next
    append(batch.works)
    for record in batch.metRecords where ids.insert(String(record.id)).inserted {
      metRecords.append(record)
    }
  }

  func records(matching query: String) -> [ArtistDiscovery.MetRecord] {
    guard !query.isEmpty else { return metRecords }
    let words = query.split(separator: " ")
    return metRecords.filter { record in
      let text = "\(name) \(record.title) \(record.date) The Metropolitan Museum of Art"
      return words.allSatisfy { text.localizedStandardContains(String($0)) }
    }
  }

  var more: Bool { !Set(offsets.keys).subtracting(failed).isEmpty }
}

extension Library {
  // Typing stays local. Include the curated profile and artists already looked up
  // this session even when they have no images in the catalog.
  func artistProfiles(matching query: String) -> [ArtistMatch] {
    let key = ArtistDiscovery.fold(query)
    guard key.count >= 2, discipline != .architecture, section == "Explore",
      scope == .all || scope == .artists else { return [] }
    var profiles: [ArtistMatch] = [.xulSolar]
    for page in artistCache {
      guard let id = page.artistID, !profiles.contains(where: { $0.id == id }) else { continue }
      profiles.append(ArtistMatch(id: id, label: page.name, description: page.bio, match: nil))
    }
    return profiles.filter { ArtistDiscovery.fold($0.label).contains(key) }
  }

  func startArtist(_ name: String, match: ArtistMatch?) {
    guard ArtistDiscovery.eligible(name) else { return }
    #if DEBUG
      if CommandLine.arguments.contains("--offline-test") { return }
    #endif
    if let i = artistCache.firstIndex(where: {
      $0.name == name && (match == nil || $0.artistID == match?.id)
    }) {
      artistGallery = artistCache.remove(at: i)
      return
    }
    var local = all.filter { $0.artist == name }
    var ids = Set(local.map(\.id))
    for work in archive.saved + (archive.discovered ?? [:]).values.sorted(by: { $0.id < $1.id })
    where !work.fromSourceFile && work.artist == name && ids.insert(work.id).inserted {
      local.append(work)
    }
    artistGallery = ArtistGallery(name: name, match: match, local: local)
    findWorks()
  }

  func leaveArtist() {
    artistTask?.cancel()
    artistTask = nil
    if let page = artistGallery, !page.loading {
      artistCache.insert(page, at: 0)
      if artistCache.count > 12 { artistCache.removeLast() }
    }
    artistGallery = nil
  }

  func findWorks(retry: Bool = false) {
    guard var page = artistGallery, !page.loading else { return }
    let sources = retry ? page.failed : Set(page.offsets.keys).subtracting(page.failed)
    guard !sources.isEmpty else { return }
    page.loading = true
    artistGallery = page
    let discovery = artistDiscovery
    artistTask = Task { [page] in
      await withTaskGroup(of: (ArtistDiscovery.Source, ArtistDiscovery.Batch?).self) { group in
        for source in sources {
          group.addTask {
            do {
              let batch = try await discovery.page(
                source, name: page.name, bio: page.bio,
                artistID: page.artistID, offset: page.offsets[source] ?? 0)
              return (source, batch)
            } catch {
              #if DEBUG
                if CommandLine.arguments.contains("--artist-live") {
                  print(source.name, error.localizedDescription)
                }
              #endif
              return (source, nil)
            }
          }
        }
        for await (source, batch) in group {
          guard !Task.isCancelled else { return }
          artistGallery?.merge(batch, from: source)
        }
      }
      guard !Task.isCancelled else { return }
      artistGallery?.loading = false
    }
  }

  // Keep only metadata needed to reopen history and annotations after a relaunch.
  func retainDiscoveries() {
    var retained = archive.discovered ?? [:]
    if let active, catalog[active.id] == nil, active.validDiscovery { retained[active.id] = active }
    let recent = Set(archive.recent ?? [])
    let lessons = Set((archive.courses ?? []).flatMap { $0.lessons.map(\.workID) })
    retained = retained.filter { id, _ in
      lessons.contains(id) || recent.contains(id) || archive.bookmarks?.contains(id) == true || archive.spots[id] != nil || archive.notes[id]?.isEmpty == false
        || archive.hasConversation(id)
    }
    if retained != archive.discovered ?? [:] { archive.discovered = retained }
  }
}
