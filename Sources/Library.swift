import ImageIO
import SwiftUI

enum Problem: LocalizedError {
  case reason(String)
  var errorDescription: String? {
    if case .reason(let s) = self { return s }
    return nil
  }
}
let fm = FileManager.default
let home: URL = {
  #if DEBUG
    if let path = ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] {
      return URL(fileURLWithPath: path).appendingPathComponent("TestLibrary")
    }
  #endif
  return fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
    "Vesper", isDirectory: true)
}()
let gallery = home.appendingPathComponent("Paintings", isDirectory: true)
let resources = Bundle.main.resourceURL!
let network: URLSession = {
  let config = URLSessionConfiguration.ephemeral
  config.urlCache = URLCache(memoryCapacity: 32 << 20, diskCapacity: 0)
  config.timeoutIntervalForRequest = 35
  config.httpMaximumConnectionsPerHost = 4
  return URLSession(configuration: config)
}()

struct Work: Identifiable, Hashable, Codable {
  var row: [String]
  var onlineBuilding: Building?
  var imported: ImportedItem?
  var creationPlace: MapPlace?
  var id: String { row[0] }
  var title: String { building?.title ?? row[1] }
  var artist: String { building?.architect ?? row[2].components(separatedBy: "|").first ?? row[2] }
  var year: String { building?.date ?? row[3] }
  var medium: String { building?.use ?? row[4] }
  var size: String { building?.style ?? row[5] }
  var museum: String {
    building.map { [$0.city, $0.country].filter { !$0.isEmpty }.joined(separator: ", ") }
      ?? (row.count > 9 ? row[6] : "The Metropolitan Museum of Art")
  }
  var bio: String { building == nil ? row[8].replacingOccurrences(of: "|", with: " • ") : museum }
  var file: URL {
    let ext = fromSourceFile ? originalURL?.pathExtension.lowercased() ?? "" : ""
    let suffix = ["png", "jpeg", "tif", "tiff", "webp", "heic", "avif"].contains(ext) ? ext : "jpg"
    return gallery.appendingPathComponent(id + "." + suffix)
  }
  var valid: Bool {
    if let onlineBuilding {
      return row.count == 1 && onlineBuilding.isValidSite && onlineBuilding.views.contains { $0.id == id }
    }
    if row.count == 1 { return photo != nil }
    guard row.count >= 9 else { return false }
    if fromSourceFile { return validSourceRecord }
    if CatalogExclusions.ids.contains(id) {
      if id.hasPrefix("photo-") { return row.count == 9 }
      if row.count == 9 { return Int(id) != nil }
      return (row.count == 13 || row.count == 16) && MuseumEndpoint.image.allows(originalURL)
        && source?.scheme == "https"
    }
    if wikimedia || (row.count == 13 && Int(id) != nil) { return validDiscovery }
    if external {
      return row.count >= 13 && Int(id.dropFirst(4)) != nil && row[9].hasPrefix("https://")
    }
    return Int(id) != nil || ["moholy", "black", "comp7", "delau", "cyclops", "tanguy", "klee"].contains(id)
  }
  var source: URL? {
    if let photo { return photo.source }
    return URL(
      string: row.count > 10 ? row[10] : "https://www.metmuseum.org/art/collection/search/" + id)
  }
  var external: Bool {
    fromSourceFile || wikimedia || (row.count == 13 && Int(id) != nil) || id.hasPrefix("cma-") || id.hasPrefix("nga-")
      || id.hasPrefix("sia-")
  }
  var proportion: CGFloat {
    if let photo { return photo.ratio }
    return row.count > 15 ? Double(row[15]) ?? 1 : external ? Double(row[12]) ?? 1 : 1.17
  }
  var featured: Bool { row.count >= 15 }
  var cover: URL? {
    if onlineBuilding == nil, photo?.bundled == true {
      return Bundle.main.url(forResource: id, withExtension: "jpg")
    }
    guard featured, let item = Catalog.feature.first(where: { $0.id == id }) else { return nil }
    return Bundle.main.url(forResource: item.row[11], withExtension: "jpg")
  }

  // Use the same smaller renditions as the rest of the catalog in online builds.
  var featuredPreview: URL? {
    guard featured, let originalURL else { return nil }
    let url = originalURL.absoluteString
    switch originalURL.host {
    case "images.metmuseum.org":
      return URL(string: url.replacingOccurrences(of: "/original/", with: "/web-large/"))
    case "openaccess-cdn.clevelandart.org":
      return URL(string: url.replacingOccurrences(of: "_print.jpg", with: "_web.jpg"))
    case "api.nga.gov":
      return URL(string: url.replacingOccurrences(of: "/full/full/", with: "/full/!720,720/"))
    case "upload.wikimedia.org":
      guard let name = url.split(separator: "/").last else { return nil }
      let thumb = url.replacingOccurrences(of: "https://upload.wikimedia.org/wikipedia/commons/",
        with: "https://thumb.wikimedia.org/wikipedia/commons/thumb/")
      return URL(string: thumb + "/960px-" + name)
    default: return nil
    }
  }
  var movement: String {
    if let building { return building.style }
    if let imported { return imported.movement ?? "" }
    if featured { return row[12] }
    if wikimedia, row.count == 13, let label = rawTags.split(separator: "|").last,
      ArtistDiscovery.movementArticles[String(label)] != nil { return String(label) }
    return MovementCatalog.labels[id] ?? ""
  }
  var otherMovements: [String] { MovementCatalog.additional[id] ?? [] }
  var text: String { building?.observation ?? (featured ? row[14] : "") }
  var points: [CGPoint] {
    guard featured else { return [] }
    let v = row[13].split(separator: " ").compactMap { Double($0) }
    return [CGPoint(x: v[0] / 100, y: v[1] / 100), CGPoint(x: v[2] / 100, y: v[3] / 100)]
  }
  var tags: String { rawTags.replacingOccurrences(of: "|", with: " · ") }
  var search: String {
    [
      title, artist, year, movement, otherMovements.joined(separator: " "), tags, medium, bio, text, museum,
      concepts.sorted().joined(separator: " "),
      building == nil
        ? ""
        : "architecture building " + (building?.views.map(\.label).joined(separator: " ") ?? ""),
      featured ? Taste.traits(id).joined(separator: " ") : "",
    ].joined(separator: " ").folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
  }
  static func read(_ name: String) -> [Work] {
    let data = try! Data(contentsOf: resources.appendingPathComponent(name + ".json"))
    return try! JSONDecoder().decode([[String]].self, from: data).map { Work(row: $0) }
  }
}

func decode(_ data: Data, _ limit: Int? = nil) -> CGImage? {
  guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
  let info = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
  let width = info?[kCGImagePropertyPixelWidth] as? Int ?? 0
  let height = info?[kCGImagePropertyPixelHeight] as? Int ?? 0
  let edge = max(width, height)
  let large = edge > 8192 || Double(width) * Double(height) > 48_000_000
  if limit == nil, (info?[kCGImagePropertyOrientation] as? Int ?? 1) == 1 {
    // Keep the original raster for tiles. Defer decoding large images until drawn.
    return CGImageSourceCreateImageAtIndex(
      src, 0,
      [
        kCGImageSourceShouldCache: !large,
        kCGImageSourceShouldCacheImmediately: !large,
      ] as CFDictionary)
  }
  // ImageIO applies EXIF orientation here. A full-size request has no thumbnail cap.
  var options: [CFString: Any] = [
    kCGImageSourceCreateThumbnailFromImageAlways: true,
    kCGImageSourceCreateThumbnailWithTransform: true,
    kCGImageSourceShouldCacheImmediately: limit != nil || !large,
  ]
  if let limit {
    options[kCGImageSourceThumbnailMaxPixelSize] = edge > 0 ? min(edge, limit) : limit
  }
  return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
}
func jpeg(_ image: CGImage, limit: CGFloat = 1280) -> String? {
  let scale = min(1, limit / CGFloat(max(image.width, image.height)))
  guard
    let ctx = CGContext(
      data: nil, width: max(1, Int(CGFloat(image.width) * scale)),
      height: max(1, Int(CGFloat(image.height) * scale)), bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
  else { return nil }
  ctx.interpolationQuality = .high
  ctx.draw(image, in: CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
  guard let img = ctx.makeImage(),
    let data = NSBitmapImageRep(cgImage: img).representation(
      using: .jpeg, properties: [.compressionFactor: 0.85])
  else { return nil }
  return "data:image/jpeg;base64," + data.base64EncodedString()
}
actor Pictures {
  static let shared = Pictures()
  @MainActor var sources: Catalog.Sources = .standard
  private var urls = [String: (URL, URL)]()
  private var downloading = [String: Task<Data, Error>]()
  let cache = NSCache<NSString, NSData>()
  let thumbs = NSCache<NSString, CGImage>()
  private let images: MuseumImages
  init(images: MuseumImages = MuseumImages()) {
    self.images = images
    cache.totalCostLimit = 105 << 20
    thumbs.totalCostLimit = 130 << 20
  }
  func remote(_ w: Work, small: Bool) async throws -> URL {
    if w.fromSourceFile {
      guard let work = await sources.records[w.id], work.row[9] == w.row[9], work.row[11] == w.row[11],
        let url = URL(string: work.row[small ? 11 : 9]) else {
        throw Problem.reason("This source is no longer installed. The image isn’t available offline.")
      }
      return url
    }
    guard !CatalogExclusions.ids.contains(w.id), !CatalogExclusions.excludes(w.originalURL) else {
      throw Problem.reason("This image requires a separately installed source.")
    }
    if let photo = w.photo { return small ? photo.preview : photo.original }
    if small, let preview = w.featuredPreview { return preview }
    if w.external || w.featured, let url = URL(string: small && !w.featured ? w.row[11] : w.row[9])
    {
      return url
    }
    if let pair = urls[w.id] { return small ? pair.0 : pair.1 }
    let api = URL(
      string: "https://collectionapi.metmuseum.org/public/collection/v1/objects/" + w.id)!
    let record = try await images.record(api)
    guard record.isPublicDomain, let path = record.primaryImage,
      let url = URL(string: path), url.scheme == "https"
    else { throw Problem.reason("The museum has no open image for this record right now.") }
    let preview = record.primaryImageSmall.flatMap { URL(string: $0) }
    let smallURL = preview?.scheme == "https" ? preview! : url
    urls[w.id] = (smallURL, url)
    return small ? smallURL : url
  }
  func bytes(_ w: Work, small: Bool = false) async throws -> Data {
    guard w.valid else { throw Problem.reason("Unrecognized artwork.") }
    // Catalogs without a separate preview share the original download and cache entry.
    let preview = small && !(w.fromSourceFile && w.row[9] == w.row[11])
    let key = w.imageCacheKey + (preview ? "-sm" : "")
    if small, let cover = w.cover { return try Data(contentsOf: cover) }
    if fm.fileExists(atPath: w.file.path) {
      return try Data(contentsOf: w.file, options: .mappedIfSafe)
    }
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("--offline-test")
        || (self === Pictures.shared && CommandLine.arguments.contains("--source-test")) {
        throw Problem.reason("Offline test")
      }
    #endif
    if let d = cache.object(forKey: key as NSString) { return d as Data }
    if let task = downloading[key] { return try await task.value }
    let task = Task<Data, Error> {
      let url = try await remote(w, small: preview)
      do {
        return try await images.image(url, imported: w.fromSourceFile)
      } catch {
        // A refreshed record may point to a new image location.
        urls[w.id] = nil
        throw error
      }
    }
    downloading[key] = task
    defer { downloading[key] = nil }
    let data = try await task.value
    cache.setObject(data as NSData, forKey: key as NSString, cost: data.count)
    return data
  }
  func thumb(_ w: Work, size: Int) async throws -> CGImage {
    let k = (w.imageCacheKey + "-\(size)") as NSString
    if let im = thumbs.object(forKey: k) { return im }
    let d = try await bytes(w, small: true)
    try Task.checkCancellation()
    guard
      let im = await Task.detached(priority: .userInitiated, operation: { decode(d, size) }).value
    else {
      cache.removeObject(forKey: (w.imageCacheKey + "-sm") as NSString)
      throw Problem.reason("Cannot read this image.")
    }
    thumbs.setObject(im, forKey: k, cost: im.bytesPerRow * im.height)
    return im
  }
  func original(_ w: Work) async throws -> CGImage {
    let data = try await bytes(w)
    try Task.checkCancellation()
    guard
      let im = await Task.detached(priority: .userInitiated, operation: { decode(data) })
        .value
    else { throw Problem.reason("Cannot decode the original.") }
    return im
  }
  func save(_ w: Work) async throws {
    let d = try await bytes(w)
    guard decode(d, 80) != nil else { throw Problem.reason("Download could not be verified.") }
    try d.write(to: w.file, options: .atomic)
  }
}
struct Exchange: Codable, Identifiable {
  var id = UUID()
  var question: String
  var answer: String
  var region: CGRect?
}
struct Archive: Codable {
  var sites: [Building]?
  var routes: [SiteRoute]?
  var bookmarks: [String]?
  var discipline: Discipline?
  var saved: [Work] = []
  var playlists: [TVPlaylist]?
  // Preserve older personal records on disk without exposing them to the gallery or guide.
  var legacyImports: [Work]?
  var legacyPlaylists: [TVPlaylist]?
  var courses: [Course]?
  var tourProgress: [String: TourProgress]?
  var notes: [String: String] = [:]
  // Older versions recorded no identity. Preserve these locally without assigning an owner.
  private var chats: [String: [Exchange]] = [:]
  private var accountChats: [String: [String: [Exchange]]]?
  var spots: [String: CGRect] = [:]
  var preferences = ""
  var profile: Taste?
  var introduction: Introduction?
  var discovered: [String: Work]?
  var recent: [String]?
  var searches: [String]?
  var groups: [Album]?
  var journey: Course?
  var latestTour: String?
  var understood: [String]?
  var studied: [String]?
  var rememberHistory: Bool?
  var tailorAI: Bool?
  func conversations(for owner: String?) -> [String: [Exchange]] {
    guard let owner else { return [:] }
    return accountChats?[owner] ?? [:]
  }

  func hasConversation(_ work: String) -> Bool {
    chats[work]?.isEmpty == false || accountChats?.values.contains { $0[work]?.isEmpty == false } == true
  }

  mutating func append(_ exchange: Exchange, to work: String, owner: String) {
    if accountChats == nil { accountChats = [:] }
    accountChats?[owner, default: [:]][work, default: []].append(exchange)
  }

  mutating func clearConversation(_ work: String, owner: String) {
    accountChats?[owner]?[work] = nil
    if accountChats?[owner]?.isEmpty == true { accountChats?[owner] = nil }
  }

  mutating func forgetConversations(for owner: String) {
    accountChats?[owner] = nil
  }

  mutating func restoreCollection() {
    func isLegacyImport(_ work: Work) -> Bool { work.row.first?.hasPrefix("local-") == true }
    // Older architecture saves stored only an ID. Keep the saved file accessible
    // when its catalog metadata disappears, without making any new requests.
    func offlineRecord(_ work: Work) -> Work {
      guard work.row.count == 1, work.id.hasPrefix("photo-"), work.onlineBuilding == nil,
        CatalogExclusions.ids.contains(work.id) else { return work }
      return Work(row: [work.id, "Saved photograph", "Previous catalog", "", "", "", "", "", ""])
    }
    saved = saved.map(offlineRecord)
    let imports = saved.filter(isLegacyImport)
    if !imports.isEmpty { legacyImports = imports }
    let shows = playlists?.filter { $0.works.contains(where: isLegacyImport) } ?? []
    if !shows.isEmpty { legacyPlaylists = shows }
    saved.removeAll { !$0.valid }
    playlists = playlists?.compactMap { show in
      var clean = show
      clean.works = show.works.map(offlineRecord).filter(\.valid)
      return clean.works.isEmpty ? nil : clean
    }
  }
}
enum Catalog {
  static let feature = Work.read("feature")
  static let all: [Work] = {
    let ids = Set(feature.map(\.id))
    let others = Work.read("index") + Work.read("museums") + Work.read("more") + Work.read("mexico")
    return feature + Architecture.covers + PlaceCollection.data.pictures.map(\.work) + others.filter { !ids.contains($0.id) }
  }()
  static let records = Dictionary(
    uniqueKeysWithValues: (all + Architecture.data.buildings.flatMap { $0.works.dropFirst() }).map {
      ($0.id, $0)
    })
  static let mixed: [Work] = {
    var list = all.filter { $0.building == nil }
    for (i, work) in Architecture.covers.enumerated() {
      list.insert(work, at: min(list.count, i * 5 + 1))
    }
    return list
  }()
  static let terms = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0.search) })
}
// Only views reading the search text need to update on every keystroke.
@Observable private final class SearchText { var value = "" }

@MainActor final class Library: ObservableObject {
  @Published var archive = Archive()
  @Published var discipline = Discipline.all
  @Published var conversation: Connection?
  @Published var connectionRevealed = false
  @Published var mapFocus: Work?
  @Published var section = "For You"
  @Published var shelf = "Saved"
  @Published var albumID: UUID?
  @Published var setupStep: Int? { didSet { checkpoint() } }
  @Published var draftDiscipline: Discipline? { didSet { checkpoint() } }
  @Published var draft = Taste() { didSet { checkpoint() } }
  private var loaded = false
  func checkpoint() {
    guard loaded, let setupStep else { return }
    archive.introduction = Introduction(
      step: setupStep, answers: draft, paintings: roundTwo, paused: false,
      revising: revisingProfile, first: roundOne, third: roundThree, basis: roundBasis,
      discipline: draftDiscipline
    )
    write()
  }
  @Published var roundOne: [String] = []
  @Published var roundTwo: [String] = []
  @Published var roundThree: [String] = []
  var roundBasis: [String: [String]] = [:]
  @Published var discoverySeed = 0
  @Published var editingTaste = false
  @Published var looking = false
  @Published var revealed = false
  @Published var revisit: CGRect?
  @Published var grouping: Work?
  private(set) var canWrite = true
  @Published private(set) var saveFailed = false
  @Published var tourID: String?
  @Published var finishedTour: Course?
  @Published private(set) var scope: CatalogScope = .all
  enum HomeAnchor: Hashable { case today, selection, buildings }
  @Published var homeAnchor: HomeAnchor?
  private var artistSearch = ""
  private var movementSearch = ""
  private var artistOrigin: CatalogScope = .artists
  private let searchText = SearchText()
  var query: String {
    get { searchText.value }
    set { searchText.value = newValue }
  }
  @Published var active: Work? {
    didSet {
      if oldValue?.id != active?.id {
        looking = false
        revisit = nil
        if let active, archive.rememberHistory != false {
          archive.recent =
            [active.id] + Array((archive.recent ?? []).filter { $0 != active.id }.prefix(79))
          write()
        }
      }
    }
  }
  @Published var pair: Work? {
    didSet { if pair == nil { conversation = nil } }
  }
  @Published var choosing = false
  @Published var pending = Set<String>()
  @Published var problem = ""
  @Published var removing: Work?
  @Published var notice = ""
  private var noticeTimer: Task<Void, Never>?
  @Published var panel = false
  @Published var ask = false
  @Published var about = false
  @Published var settings = false
  @Published var focusSearch = false
  @Published var filterLimit = 40
  @Published var movementPage = MovementPage()
  var movementTask: Task<Void, Never>?
  @Published var artistGallery: ArtistGallery?
  var artistCache = [ArtistGallery]()
  var artistTask: Task<Void, Never>?
  var artistDiscovery = ArtistDiscovery()
  var viewing: [Work] = []
  let feature = Catalog.feature
  @Published var sources = Catalog.Sources.standard
  @Published var updatingSources = false
  var sourceFailure: String?
  var all: [Work] { sources.all }
  var catalog = Catalog.records
  var sites = SiteIndex()
  let location = home.appendingPathComponent("Library.json")
  init() {
    do {
      try fm.createDirectory(at: gallery, withIntermediateDirectories: true)
      if fm.fileExists(atPath: location.path) {
        archive = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: location))
        archive.discovered = archive.discovered?.filter {
          $0.value.validDiscovery && $0.key == $0.value.id
        }
        restoreSites()
        archive.restoreCollection()
      }
    } catch {
      canWrite = false
      saveFailed = true
      problem =
        "Your library couldn't be read. Changes cannot be saved until it is restored. "
        + error.localizedDescription
    }
    restoreSources()
    if let journey = archive.journey, journey.lessons.contains(where: { record($0.workID) == nil }) {
      archive.journey = makeJourney(taste)
    }
    discipline = archive.discipline ?? .all
    if let saved = archive.introduction, !saved.paused {
      restoreIntroduction(saved)
    } else if archive.profile == nil {
      setupStep = 0
    }
    loaded = true
    if archive.introduction?.first == nil && setupStep != nil && setupStep != 0 { checkpoint() }
    let selection = sources
    Pictures.shared.sources = selection
    Task.detached(priority: .utility) {
      _ = Catalog.terms.count
      _ = selection.index.years.count
    }
  }
  func forgetConversations(for owner: String) throws {
    guard canWrite else { throw Problem.reason("Restore the unreadable library before forgetting an account.") }
    var updated = archive
    updated.forgetConversations(for: owner)
    try JSONEncoder().encode(updated).write(to: location, options: .atomic)
    archive = updated
  }

  func eraseLocalLibrary() throws {
    guard canWrite else { throw Problem.reason("Vesper cannot identify your saved images. Restore the unreadable library before deleting it.") }
    guard pending.isEmpty else { throw Problem.reason("Wait for image saves to finish.") }
    // Only remove recorded files, never the directory or arbitrary files added in Finder.
    for folder in [home, gallery] where fm.fileExists(atPath: folder.path) {
      guard try fm.attributesOfItem(atPath: folder.path)[.type] as? FileAttributeType == .typeDirectory
      else { throw Problem.reason("Cannot erase a linked library folder.") }
    }
    var names = Set(archive.saved.filter { $0.valid }.map { $0.file.lastPathComponent })
    for work in archive.legacyImports ?? [] where work.row.count > 9 {
      guard work.id.hasPrefix("local-"), UUID(uuidString: String(work.id.dropFirst(6))) != nil
      else { continue }
      names.insert(work.id + "." + work.row[9])
    }
    var files = [URL]()
    if fm.fileExists(atPath: gallery.path) {
      files = try fm.contentsOfDirectory(at: gallery, includingPropertiesForKeys: nil)
        .filter { names.contains($0.lastPathComponent) }
    }
    if fm.fileExists(atPath: location.path) { files.append(location) }
    if fm.fileExists(atPath: Self.sourceLocation.path) { files.append(Self.sourceLocation) }
    for file in files {
      guard try fm.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType == .typeRegular
      else { throw Problem.reason("Cannot erase a linked file or directory in the library.") }
    }
    for file in files { try fm.removeItem(at: file) }
    canWrite = false
    artistTask?.cancel()
    archive = Archive()
    Pictures.shared.sources = .standard
  }

  func write() {
    guard canWrite else { return }
    retainDiscoveries()
    do {
      try JSONEncoder().encode(archive).write(to: location, options: .atomic)
      if saveFailed { saveFailed = false }
    } catch {
      saveFailed = true
      problem = error.localizedDescription
    }
  }
  func has(_ w: Work) -> Bool { archive.saved.contains { $0.id == w.id } }
  func collect(_ w: Work) {
    if has(w) {
      removing = w
      return
    }
    guard !pending.contains(w.id) else { return }
    pending.insert(w.id)
    Task {
      defer { pending.remove(w.id) }
      do {
        try await Pictures.shared.save(w)
        archive.saved.insert(w, at: 0)
        write()
        message("Saved for offline viewing")
      } catch { problem = error.localizedDescription }
    }
  }
  func remove(_ w: Work) {
    do {
      if fm.fileExists(atPath: w.file.path) { try fm.trashItem(at: w.file, resultingItemURL: nil) }
      archive.saved.removeAll { $0.id == w.id }
      archive.groups = archive.groups?.map { album in
        var updated = album
        updated.ids.removeAll { $0 == w.id }
        return updated
      }
      write()
    } catch { problem = error.localizedDescription }
  }
  func message(_ s: String) {
    noticeTimer?.cancel()
    notice = s
    noticeTimer = Task { [weak self] in
      try? await Task.sleep(for: .seconds(2))
      if !Task.isCancelled { self?.notice = "" }
    }
  }
  func switchSection(_ s: String) {
    leaveArtist()
    movementTask?.cancel()
    movementTask = nil
    movementPage = MovementPage()
    rememberQuery()
    shelf = "Saved"
    albumID = nil
    mapFocus = nil
    section = s
    query = ""
    scope = .all
    homeAnchor = s == "For You" ? .today : nil
    artistSearch = ""
    artistOrigin = .artists
    movementSearch = ""
    filterLimit = 40
  }
  func open(_ w: Work, _ works: [Work]) {
    guard !w.fromSourceFile || sources.records[w.id] != nil || has(w) else { return }
    if choosing, active != nil {
      if w.id != active?.id {
        pair = w
        choosing = false
        panel = false
      }
      return
    }
    tourID = nil
    rememberQuery()
    looking = false
    revisit = nil
    viewing = works
    active = w
    pair = nil
    panel = false
    ask = false
  }
  func close() {
    tourID = nil
    active = nil
    looking = false
    pair = nil
    choosing = false
    panel = false
    ask = false
  }
  func next(_ step: Int) {
    if tourID != nil {
      moveLesson(step)
      return
    }
    guard viewing.count > 1, let current = active,
      let ix = viewing.firstIndex(of: current)
        ?? viewing.firstIndex(where: { $0.workID == current.workID })
    else {
      return
    }
    let eligible = viewing.filter { $0.id != pair?.id }
    guard !eligible.isEmpty else { return }
    let i = eligible.firstIndex(of: viewing[ix]) ?? 0
    active = eligible[(i + step + eligible.count) % eligible.count]
  }
  func learn(_ ai: Bool) {
    if panel && ask == ai {
      panel = false
    } else {
      ask = ai
      panel = true
    }
  }
  func browse(_ selection: CatalogScope, match: ArtistMatch? = nil) {
    let origin = scope
    let prior = query
    let previousSearch = scope == .movements ? query : movementSearch
    switchSection("Explore")
    scope = selection
    if case .movement = selection { movementSearch = previousSearch }
    if selection.isArtist {
      if case .movement = origin {
        artistOrigin = origin
        movementSearch = previousSearch
      }
      if origin == .artists || origin == .all || artistOrigin != .artists { artistSearch = prior }
    }
    if case .artist(let name) = selection, discipline != .architecture,
      !buildings.contains(where: { $0.artist == name })
    {
      startArtist(name, match: match)
    }
  }
  func backToMovements() {
    let previous = movementSearch
    browse(.movements)
    query = previous
  }
  var artistBackLabel: String {
    artistOrigin == .artists ? "Back to creators" : "Back to " + artistOrigin.title
  }
  func backToArtists() {
    let previous = artistSearch
    browse(artistOrigin)
    query = previous
  }
  func byArtist(_ name: String) {
    close()
    browse(.artist(name))
  }
  func jumpToSelection() {
    switchSection("For You")
    homeAnchor = discipline == .architecture ? .buildings : .selection
  }
  func results(conversationOwner: String? = nil) -> [Work] {
    GallerySearch(self, conversationOwner: conversationOwner).matches()
  }
}
