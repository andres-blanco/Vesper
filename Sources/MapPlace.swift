import Foundation

// A site belongs to the building, never to the camera that took a particular view.
// A painting's origin may be known only at the scale of a country.
struct MapPlace: Hashable, Codable {
  enum Scale: String, Codable { case site, locality, region }
  let name: String
  let latitude, longitude: Double
  let scale: Scale

  var valid: Bool {
    (-90...90).contains(latitude) && (-180...180).contains(longitude)
      && (1...180).contains(name.count) && !name.allSatisfy(\.isWhitespace)
  }

  static func wikidata(_ point: String?, name: String, scale: Scale) -> MapPlace? {
    guard let point, point.hasPrefix("Point("), point.hasSuffix(")") else { return nil }
    let values = point.dropFirst(6).dropLast().split(separator: " ")
    guard values.count == 2, let lon = Double(values[0]), let lat = Double(values[1]) else {
      return nil
    }
    let place = MapPlace(name: name, latitude: lat, longitude: lon, scale: scale)
    guard place.valid else { return nil }
    // Reuse bundled place precision when Wikidata returns the same city or country.
    if scale != .site, let known = origins[name],
      abs(known.latitude - lat) < 0.001, abs(known.longitude - lon) < 0.001 {
      return known
    }
    return place
  }

  private static let origins = Dictionary(
    catalog.values.filter { $0.scale != .site }.map { ($0.name, $0) },
    uniquingKeysWith: { first, _ in first })

  static let catalog: [String: MapPlace] = {
    struct Group: Decodable {
      let place: MapPlace
      let works: [String]
    }
    let url = resources.appendingPathComponent("locations.json")
    let groups = try! JSONDecoder().decode([Group].self, from: Data(contentsOf: url))
    return Dictionary(
      uniqueKeysWithValues: groups.flatMap { group in
        group.works.map { ($0, group.place) }
      })
  }()
}

extension Work {
  var mapPlace: MapPlace? {
    if let known = MapPlace.catalog[workID] { return known }
    guard let place = building?.location ?? creationPlace, place.valid else { return nil }
    return place
  }
}

struct MapStop: Identifiable {
  let place: MapPlace
  let works: [Work]
  var id: MapPlace { place }

  static func group(_ works: [Work]) -> [MapStop] {
    var groups = [MapPlace: [Work]]()
    var seen = Set<String>()
    for work in works {
      guard let place = work.mapPlace, seen.insert(work.workID).inserted else { continue }
      groups[place, default: []].append(work)
    }
    return groups.map { MapStop(place: $0.key, works: $0.value) }
      .sorted { $0.place.name.localizedStandardCompare($1.place.name) == .orderedAscending }
  }
}

extension Library {
  func showWorldMap(at work: Work? = nil) {
    if let work {
      close()
      if !discipline.includes(work) { changeDiscipline(.all) }
    }
    browse(.world)
    mapFocus = work
  }
}
