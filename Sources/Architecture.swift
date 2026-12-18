import Foundation

// A building is catalogued once. Each photograph has an independent, permanent file ID.
// Bundled works use a photo ID. Online discoveries keep their metadata in the library.
struct Building: Codable, Hashable, Identifiable {
  let id, title, architect, date, city, country, style, use, observation: String
  let views: [Photograph]
  var location: MapPlace?
  var works: [Work] {
    views.map { Work(row: [$0.id], onlineBuilding: isOnline ? self : nil) }
  }
  var isOnline: Bool { id.hasPrefix("site-") }
  var recordURL: URL? { isOnline ? URL(string: "https://www.wikidata.org/wiki/" + id.dropFirst(5)) : nil }
  var cover: Work { works[0] }
}

struct Photograph: Codable, Hashable, Identifiable {
  let page: Int
  var bundled: Bool? = nil
  let label, credit, license: String
  let terms, source, preview, original: URL
  let ratio: Double
  var id: String { "photo-\(page)" }
}

struct Connection: Decodable, Identifiable {
  let painting, building, heading, question, explanation: String
  let concepts: [String]
  let kind: String
  var id: String { building + "/" + painting }
  var art: Work { Catalog.records[painting]! }
  var place: Work { Architecture.byID[building]!.cover }
  func includes(_ work: Work) -> Bool { work.workID == painting || work.workID == building }
  func counterpart(_ work: Work) -> Work { work.building == nil ? place : art }
}

struct Architecture: Decodable {
  let buildings: [Building]
  let connections: [Connection]
  static let data: Architecture = {
    let url = resources.appendingPathComponent("architecture.json")
    return try! JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
  }()
  static let buildings = data.buildings + PlaceCollection.data.sites
  static let byID = Dictionary(uniqueKeysWithValues: buildings.map { ($0.id, $0) })
  static let photos = Dictionary(
    uniqueKeysWithValues: data.buildings.flatMap { b in
      b.views.map { ($0.id, (b, $0)) }
    })
  static let covers = buildings.map(\.cover)
  static let introductory = covers.filter { $0.photo?.bundled == true }
  static let ideas: [String: Set<String>] = {
    // Existing taste tags give paintings a path into architecture even
    // when there is no individually written comparison for them.
    let terms = [
      "rhythm and repetition": "Rhythm", "flat planes of color": "Color",
      "geometric structure": "Geometry", "the sweep of a landscape": "Landscape",
      "quiet moments": "Stillness", "the movement of the brush": "Movement",
      "light and atmosphere": "Light", "expressive color": "Color",
    ]
    var result = Taste.vocabulary.mapValues { Set($0.compactMap { terms[$0] }) }
    for link in data.connections {
      for id in [link.painting, link.building] {
        result[id, default: []].formUnion(link.concepts)
      }
    }
    return result
  }()
}

extension Work {
  var building: Building? { onlineBuilding ?? (id.hasPrefix("photo-") ? Architecture.photos[id]?.0 : nil) }
  var photo: Photograph? {
    guard id.hasPrefix("photo-") else { return nil }
    return onlineBuilding?.views.first { $0.id == id } ?? Architecture.photos[id]?.1
  }
  // id identifies the displayed view (and remains the legacy ID for paintings).
  var workID: String {
    if let imported { return imported.key + "-0" }
    return building?.id ?? id
  }
  var views: [Work] {
    if let imported { return imported.images.indices.map { imported.view($0, row: row) } }
    return building?.works ?? []
  }
  var viewCount: Int {
    if let imported { return imported.images.count }
    return building?.views.count ?? 0
  }
  var concepts: Set<String> { Architecture.ideas[workID] ?? [] }
  var links: [Connection] { Architecture.data.connections.filter { $0.includes(self) } }
  var rawTags: String {
    building.map { [$0.use, $0.style, $0.city, $0.country].joined(separator: "|") } ?? row[7]
  }
  var originalURL: URL? { photo?.original ?? (row.count > 9 ? URL(string: row[9]) : nil) }
}

enum Discipline: String, CaseIterable, Codable {
  case all = "All disciplines"
  case painting = "Painting"
  case architecture = "Architecture"
  func includes(_ w: Work) -> Bool {
    self == .all || (self == .architecture) == (w.building != nil)
  }
}

extension Library {
  func changeDiscipline(_ next: Discipline) {
    if discipline == next { return }
    discipline = next
    archive.discipline = next
    if scope != .world { switchSection(section) }
    write()
  }

  func toggleBookmark(_ work: Work) {
    let key = work.workID
    var ids = archive.bookmarks ?? []
    if ids.contains(key) { ids.removeAll { $0 == key } } else { ids.insert(key, at: 0) }
    archive.bookmarks = ids
    if catalog[work.id] == nil && work.validDiscovery {
      if archive.discovered == nil { archive.discovered = [:] }
      archive.discovered?[work.id] = work
    }
    write()
  }

  func availableViews(_ work: Work) -> [Work] {
    if work.fromSourceFile {
      if let current = sources.records[work.id] { return current.views }
      return work.views.filter { has($0) }
    }
    return work.views
  }

  func viewCount(_ work: Work?) -> Int {
    guard let work else { return 0 }
    if work.fromSourceFile { return availableViews(work).count }
    return work.viewCount
  }

  func changeView(_ delta: Int, right: Bool = false) {
    guard let current = right ? pair : active else { return }
    let views = availableViews(current)
    guard let i = views.firstIndex(where: { $0.id == current.id }) else { return }
    let target = views[(i + delta + views.count) % views.count]
    if right { pair = target } else { active = target }
  }

  func showConnection(_ link: Connection, from current: Work? = nil) {
    let left = current ?? link.art
    open(left, [left])
    pair = link.counterpart(left)
    conversation = link
    connectionRevealed = false
  }

  func nextConnection() {
    guard let conversation, let index = connections.firstIndex(where: { $0.id == conversation.id })
    else { return }
    showConnection(connections[(index + 1) % connections.count])
  }

  // Personalize with local selections only. All views of a building count once.
  var connections: [Connection] {
    let anchors = Set(
      taste.picks.compactMap { record($0)?.workID } + (archive.bookmarks ?? []) + archive.saved.map(\.workID))
    let ideas = Set(anchors.flatMap { Architecture.ideas[$0] ?? [] })
    let preferred = taste.preferredBuildings
    func score(_ link: Connection) -> Int {
      (anchors.contains(link.painting) || anchors.contains(link.building) ? 8 : 0)
        + ideas.intersection(link.concepts).count
        + (preferred.contains(link.building) ? 2 : 0)
    }
    return Architecture.data.connections.sorted { score($0) > score($1) }
  }
}

extension Course {
  static let connections = Course(
    id: "across-the-frame", title: "From canvas to city",
    introduction:
      "Three pairs of works trace a line, a patch of light and a waterline across disciplines.",
    lessons: ["building-sch/cma-143278", "building-kimb/437881", "building-ven/437853"].flatMap {
      id -> [Lesson] in
      let link = Architecture.data.connections.first { $0.id == id }!
      return [
        Lesson(
          link.painting, link.heading, link.question, link.art.text,
          "What would change if you could step into this scene?"),
        Lesson(
          link.place.id, link.place.title, link.place.text, link.explanation,
          "Which detail would you return to in the painting?"),
      ]
    },
    takeaway:
      "Try following an edge or a shadow from the next painting you see into the street outside.")
  static let architecture = Course(
    id: "reading-buildings", title: "Reading a building",
    introduction: "Walk around a house, follow a plan and look up into the light.",
    lessons: [
      Lesson(
        "photo-49902034", "The outline", "Start at the roof and trace the edge of each slab.",
        "The walls of the Schröder House do not meet like the sides of a closed box. One plane can continue beyond another. Look for a shadow that tells you which plane is nearer.",
        "Where would you put the corner of this house?"),
      Lesson(
        "photo-131678602", "Rooms that move", "Look for lines along which partitions could slide.",
        "Upstairs the family could divide a large room into smaller ones over the course of a day. Think about which activities need privacy and which could share a single space.",
        "How would you arrange a place to sleep?"),
      Lesson(
        "photo-28409503", "A ledge in the trees",
        "Find the long edges that reach out over the stream.",
        "At Fallingwater, Wright made terraces into outdoor rooms. Look for a way to distinguish a roof from the floor of a terrace above it.",
        "How far out would you walk?"),
      Lesson(
        "photo-15078307", "Read the plan", "Follow the outline of an outdoor space with your eye.",
        "A plan lets you see relationships that can be hidden from the outside. Start with the broad shapes before reading any labels. Look for a break in a wall that suggests a route between rooms.",
        "Where could you pass from inside to outside?"),
      Lesson(
        "photo-111045138", "Light as a material",
        "Follow the ceiling from its brightest point down the curve.",
        "Kahn placed a strip of skylight along the vault at the Kimbell. A reflector spreads daylight across the concrete. Trace the route that light has taken to reach the room.",
        "How would a flat, evenly lit ceiling feel different?"),
    ],
    takeaway:
      "When you enter a building, notice the edges, the path your body takes and the way light arrives."
  )
}

extension Library {
  var visibleCourses: [Course] {
    courses.filter { course in
      discipline == .all
        || course.lessons.allSatisfy { lesson in
          record(lesson.workID).map(discipline.includes) == true
        }
    }
  }
}
