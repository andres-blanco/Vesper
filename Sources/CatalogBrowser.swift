import SwiftUI

enum CatalogScope: Hashable {
  case all, artists, movements, world
  case artist(String)
  case movement(String)
  case place(String)
  case period(String)
  case subject(String)
  case idea(String)
  case route(String, String)
  var title: String {
    switch self {
    case .route(_, let label): return label
    case .world: return "World map"
    case .all: return "All works"
    case .movements: return "Styles & movements"
    case .artists: return "Artists & architects"
    case .artist(let name), .movement(let name), .place(let name), .period(let name),
      .subject(let name), .idea(let name):
      return name
    }
  }
  var movementName: String? {
    if case .movement(let name) = self { return name }
    return nil
  }
  var isArtist: Bool {
    if case .artist = self { return true }
    return false
  }
}

// Only use attribution and subject fields for place matches. A museum's address
// or a place in the title alone doesn't establish where a work came from.
struct CatalogIndex {
  static let ideas = Set(Architecture.ideas.values.flatMap { $0 }).sorted()
  static let shared = CatalogIndex(Catalog.all)
  private(set) var groups: [CatalogScope: [Work]] = [:]
  static let chronological: [Work] = {
    let years = shared.years
    return Catalog.all.sorted { (years[$0.id] ?? Int.max) < (years[$1.id] ?? Int.max) }
  }()
  private(set) var artistBios = [String: String]()
  private(set) var years: [String: Int] = [:]
  static let periods = [
    "Before 1000", "1000–1399", "1400–1499", "1500–1599", "1600–1699", "1700–1799", "1800–1899",
    "1900–1999", "2000 onward",
  ]
  private static let places: [String: [String]] = [
    "Argentina": ["argentine", "argentinian"],
    "China": ["chinese"], "Egypt": ["egyptian"], "Ethiopia": ["ethiopian"],
    "France": ["french"], "Germany": ["german"], "India": ["indian"],
    "Iran": ["iranian", "persia", "persian"], "Italy": ["italian"], "Japan": ["japanese"],
    "Korea": ["korean"], "Mexico": ["mexican"], "Nepal": ["nepalese"],
    "Netherlands": ["dutch"], "Spain": ["spanish"], "Tibet": ["tibetan"],
    "United Kingdom": ["england", "english", "british", "scotland", "scottish"],
    "United States": ["american", "usa"], "Brazil": ["brazilian"], "Peru": ["peruvian"],
    "Russia": ["russian"], "Turkey": ["turkish"], "Belgium": ["belgian", "flemish"],
  ]
  private static let subjects: [String: [String]] = [
    "Animals": ["birds", "cats", "dogs", "horses", "fish", "deer", "monkeys", "lions"],
    "Architecture": ["buildings", "bridges", "temples", "churches", "palaces"],
    "Flowers": ["flower", "blossoms"], "Interiors": ["interior"],
    "Landscapes": ["landscape", "mountains", "forests"],
    "Mythology": ["gods", "goddesses", "mythological figures"],
    "Portraits": ["portrait", "self-portraits"],
    "Sacred art": [
      "sacred imagery", "buddha", "christ", "saints", "virgin mary", "angels", "madonna and child",
    ],
    "Still life": ["still lifes"],
    "Water": ["rivers", "lakes", "boats", "coasts", "seascapes", "ocean", "waterfalls"],
  ]
  private static func terms(_ names: [String: [String]]) -> [String: String] {
    var result: [String: String] = [:]
    for (name, aliases) in names {
      for term in aliases + [name.lowercased()] { result[term] = name }
    }
    return result
  }

  // Estimate the start of a range. Use the CE date on dual AH/CE labels.
  private static let datePattern = try! NSRegularExpression(
    pattern:
      #"(?i)\b(?:(\d{1,2})(?:st|nd|rd|th)\b|(\d{3,4})s?\b|(\d{1,2})(?=\s*(?:[–-]\d+\s*)?(?:BCE?|CE|AD)\b))"#
  )
  static func startYear(_ label: String) -> Int? {
    let date = (label.components(separatedBy: "AH/").last ?? label) as NSString
    guard
      let match = datePattern.firstMatch(
        in: date as String, range: NSRange(location: 0, length: date.length))
    else { return nil }
    let century = match.range(at: 1).location != NSNotFound
    let group = century ? 1 : match.range(at: 2).location != NSNotFound ? 2 : 3
    guard let number = Int(date.substring(with: match.range(at: group))) else { return nil }
    let ancient = label.contains("BC") || label.contains("B.C.")
    if ancient { return -(century ? number * 100 : number) }
    return century ? (number - 1) * 100 : number
  }

  init(_ works: [Work]) { add(works) }

  mutating func add(_ works: [Work]) {
    let locations = Self.terms(Self.places)
    let subjects = Self.terms(Self.subjects)
    for work in works {
      if artistBios[work.artist] == nil, !work.bio.isEmpty { artistBios[work.artist] = work.bio }
      var scopes: Set<CatalogScope> = []
      if !work.movement.isEmpty { scopes.insert(.movement(work.movement)) }
      for label in work.otherMovements { scopes.insert(.movement(label)) }
      if let year = Self.startYear(work.year) {
        years[work.id] = year
        let i = [1000, 1400, 1500, 1600, 1700, 1800, 1900, 2000].firstIndex { year < $0 } ?? 8
        groups[.period(Self.periods[i]), default: []].append(work)
      }
      for concept in work.concepts { scopes.insert(.idea(concept)) }
      if let building = work.building {
        if !building.country.isEmpty { scopes.insert(.place(building.country)) }
        if !building.city.isEmpty { scopes.insert(.place(building.city)) }
        scopes.insert(.subject(building.use))
        for scope in scopes { groups[scope, default: []].append(work) }
        continue
      }
      let tags = work.rawTags.lowercased().split(separator: "|")
      for tag in tags {
        if let title = subjects[String(tag)] { scopes.insert(.subject(title)) }
      }
      let attribution = (work.row[8] + "|" + work.row[7]).lowercased()
      for term in attribution.split(whereSeparator: { !$0.isLetter }) {
        if let name = locations[String(term)] { scopes.insert(.place(name)) }
      }
      if attribution.contains("united states") { scopes.insert(.place("United States")) }
      if attribution.contains("united kingdom") { scopes.insert(.place("United Kingdom")) }
      for scope in scopes { groups[scope, default: []].append(work) }
    }
    for key in groups.keys {
      guard case .movement(let name) = key, let group = groups[key] else { continue }
      groups[key] = MovementCatalog.arrange(group, named: name)
    }
  }
}

struct CatalogMenu: View {
  private struct Selection: Equatable {
    let discipline: Discipline
    let sources: Catalog.Sources
  }
  @EnvironmentObject var lib: Library
  @State private var bundledChoices = Set<CatalogScope>()

  @concurrent private static func choices(for discipline: Discipline, sources: Catalog.Sources) async -> Set<CatalogScope> {
    let groups = sources.index.groups
    return Set(groups.compactMap { key, works in
      discipline == .all || works.contains(where: discipline.includes) ? key : nil
    })
  }

  @ViewBuilder func option(_ scope: CatalogScope) -> some View {
    Button {
      lib.browse(scope)
    } label: {
      if lib.scope == scope {
        Label(scope.title, systemImage: "checkmark")
      } else {
        Text(scope.title)
      }
    }
  }
  var body: some View {
    Menu {
      option(.all)
      option(.world)
      option(.artists)
      option(.movements)
      Divider()
      let scopes = lib.discipline == .painting
        ? bundledChoices : bundledChoices.union(lib.sites.index.groups.keys)
      let choices = scopes.sorted { $0.title < $1.title }
      if let routes = lib.archive.routes, !routes.isEmpty, lib.discipline != .painting {
        Menu("Online discoveries") {
          ForEach(routes) { route in option(.route(route.id, route.name)) }
        }
      }
      Menu("Ideas") {
        ForEach(choices, id: \.self) { scope in if case .idea = scope { option(scope) } }
      }
      Menu("Places") {
        ForEach(choices, id: \.self) { scope in if case .place = scope { option(scope) } }
      }
      Menu("Periods") {
        ForEach(CatalogIndex.periods, id: \.self) { period in
          if choices.contains(.period(period)) { option(.period(period)) }
        }
      }
      Menu("Subjects & building types") {
        ForEach(choices, id: \.self) { scope in if case .subject = scope { option(scope) } }
      }
    } label: {
      Text("Browse")
    }
    .menuStyle(.borderlessButton).fixedSize().help(
      "Artists, movements, places, periods and subjects")
    .task(id: Selection(discipline: lib.discipline, sources: lib.sources)) {
      let choices = await Self.choices(for: lib.discipline, sources: lib.sources)
      if !Task.isCancelled { bundledChoices = choices }
    }
  }
}
