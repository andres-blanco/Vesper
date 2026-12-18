import Foundation

extension Catalog {
  // Each gallery search holds one immutable snapshot, including during an import.
  final class Sources: Equatable, Sendable {
    static let standard = Sources()
    static func == (lhs: Sources, rhs: Sources) -> Bool { lhs === rhs }

    let files: [SourceFile]
    let records: [String: Work]
    let all: [Work]
    let mixed: [Work]
    let extraTerms: [String: String]
    private let combined: CatalogIndex?
    var index: CatalogIndex { combined ?? CatalogIndex.shared }

    private init() {
      files = []
      records = [:]
      all = Catalog.all
      mixed = Catalog.mixed
      extraTerms = [:]
      combined = nil
    }

    init(_ files: [SourceFile]) throws {
      var ids = Set<String>()
      var works = [Work]()
      var entries = [String: Work]()
      for file in files {
        guard ids.insert(file.id).inserted else { throw Problem.reason("Duplicate source ID “\(file.id)”.") }
        for work in try file.records() {
          works.append(work)
          for view in work.views {
            guard Catalog.records[view.id] == nil, entries.updateValue(view, forKey: view.id) == nil
            else { throw Problem.reason("Duplicate work ID “\(view.id)”.") }
          }
        }
      }
      self.files = files
      records = entries
      all = Catalog.all + works
      mixed = Catalog.mixed + works
      extraTerms = Dictionary(uniqueKeysWithValues: works.map { ($0.id, $0.search) })
      var index = CatalogIndex.shared
      index.add(works)
      combined = index
    }
  }
}

extension Library {
  static let sourceLocation = home.appendingPathComponent("Sources.json")

  func restoreSources() {
    guard fm.fileExists(atPath: Self.sourceLocation.path) else { return }
    do {
      let files = try JSONDecoder().decode([SourceFile].self, from: Data(contentsOf: Self.sourceLocation))
      if !files.isEmpty { install(try Catalog.Sources(files)) }
    } catch {
      sourceFailure = "Couldn’t read Sources.json. \(error.localizedDescription)"
    }
  }

  private func install(_ next: Catalog.Sources) {
    for id in sources.records.keys { catalog[id] = nil }
    catalog.merge(next.records) { _, updated in updated }
    sources = next
    Pictures.shared.sources = next
  }

  func updateSources(_ files: [SourceFile]) async throws {
    guard !updatingSources, sourceFailure == nil, canWrite else {
      throw Problem.reason("Source changes aren’t available right now.")
    }
    updatingSources = true
    defer { updatingSources = false }
    let next = try await Task.detached(priority: .userInitiated) {
      files.isEmpty ? Catalog.Sources.standard : try Catalog.Sources(files)
    }.value
    try Task.checkCancellation()
    guard canWrite else { throw Problem.reason("The library has been closed.") }
    try JSONEncoder().encode(files).write(to: Self.sourceLocation, options: .atomic)
    let changed = Set(sources.records.values.map(\.artist) + next.records.values.map(\.artist))
    if let tourID, tourID.hasPrefix("source-") { close() }
    install(next)
    artistCache.removeAll { changed.contains($0.name) }
    if let page = artistGallery, changed.contains(page.name) {
      artistTask?.cancel()
      artistGallery = nil
      filterLimit = 40
      startArtist(page.name, match: page.artistID.map {
        ArtistMatch(id: $0, label: page.name, description: page.bio, match: nil)
      })
    }
    func refreshed(_ work: Work) -> Work? {
      guard work.fromSourceFile else { return work }
      return has(work) ? work : next.records[work.id]
    }
    if let active, active.fromSourceFile {
      if let work = refreshed(active) { self.active = work } else { close() }
    }
    if let pair, pair.fromSourceFile { self.pair = refreshed(pair) }
    viewing = viewing.compactMap(refreshed)
  }
}
