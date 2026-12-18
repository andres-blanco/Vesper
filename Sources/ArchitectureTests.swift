#if DEBUG
  import SwiftUI

  @MainActor enum ArchitectureTests {
    private static func checkMap(_ lib: Library) async throws {
      let ids = Set(Catalog.all.map(\.workID))
      assert(MapPlace.catalog.keys.allSatisfy(ids.contains))
      assert(MapPlace.catalog.values.allSatisfy(\.valid))
      for building in Architecture.buildings {
        let site = building.cover.mapPlace
        assert(site?.scale == .site && building.works.allSatisfy { $0.mapPlace == site })
      }
      for point in ["Point(1 91)", "Point(182 0)", "Point(0 nan)", "Point(0)", ""] {
        assert(MapPlace.wikidata(point, name: "Invalid", scale: .site) == nil)
      }
      let painting = Catalog.records["436535"]!
      assert(painting.mapPlace?.name == "Saint-Rémy-de-Provence")
      let unknown = Work(row: ["123456789", "Paris", "Painter", "", "", "", "London", "France", "French"])
      assert(unknown.mapPlace == nil)
      lib.discipline = .all
      lib.showWorldMap(at: painting)
      let result = try await GallerySearch(lib).results()
      let stops = result.stops!
      let works = stops.flatMap(\.works)
      assert(works.count == MapPlace.catalog.count && Set(works.map(\.workID)).count == works.count)
      let pins = MapPin.pins(stops, selected: painting.mapPlace, spacing: 10_000_000)
      assert(pins.count < stops.count && pins.first?.id == painting.mapPlace)
      assert(pins.reduce(0) { $0 + $1.count } == works.count)
      lib.changeDiscipline(.architecture)
      assert(lib.scope == .world && lib.results().count == Architecture.buildings.count)
      lib.changeDiscipline(.painting)
      lib.query = "saint-remy"
      let group = lib.results()
      assert(group.contains(painting) && group.allSatisfy { $0.building == nil })
      lib.openTile(painting, group)
      lib.close()
      assert(lib.scope == .world && lib.query == "saint-remy")
      lib.changeDiscipline(.all)
      lib.switchSection("Explore")
      assert(lib.mapFocus == nil)
    }

    static func run(_ lib: Library) async throws {
      try await checkMap(lib)
      let data = Architecture.data
      let views = data.buildings.flatMap(\.works)
      let ids = Set(views.map(\.id))
      assert(ids.count == views.count && data.buildings.allSatisfy { $0.views.count > 1 })
      assert(Set(data.connections.map(\.id)).count == data.connections.count)
      for link in data.connections {
        assert(link.art.featured && link.place.photo != nil)
        assert(
          link.art.concepts.isSuperset(of: link.concepts)
            && link.place.concepts.isSuperset(of: link.concepts))
      }
      for view in views {
        let photo = view.photo!
        assert(view.valid && lib.resolve(view.id) == view)
        assert(
          photo.preview.host == "thumb.wikimedia.org"
            && photo.original.host == "upload.wikimedia.org")
        assert(
          photo.terms.host == "creativecommons.org" && photo.source.host == "commons.wikimedia.org")
        assert(!photo.credit.isEmpty && photo.ratio > 0 && photo.preview != photo.original)
        assert(!fm.fileExists(atPath: view.file.path))
      }
      let old = try JSONDecoder().decode(
        Archive.self,
        from: Data(
          #"{"saved":[],"preferences":"","spots":{},"notes":{"klee":"Keep"},"chats":{}}"#.utf8))
      assert(old.bookmarks == nil && old.notes["klee"] == "Keep")
      lib.finishSetup(Taste())
      lib.changeDiscipline(.architecture)
      lib.switchSection("Explore")
      assert(lib.results().count == Architecture.buildings.count)
      lib.query = "curutchet"
      assert(lib.results().isEmpty)
      lib.query = "Schröder"
      assert(lib.results().first?.building?.city == "Utrecht")
      lib.changeDiscipline(.all)
      lib.browse(.idea("Geometry"))
      assert(lib.results().contains { $0.photo != nil } && lib.results().contains { $0.featured })
      let link = data.connections[0]
      lib.showConnection(link)
      assert(lib.active == link.art && lib.pair == link.place && !lib.connectionRevealed)
      lib.changeView(1, right: true)
      let view = lib.pair!
      assert(view != link.place && view.workID == link.place.workID)
      lib.toggleBookmark(view)
      let restored = Library()
      restored.switchSection("Collection")
      restored.shelf = "Bookmarks"
      assert(restored.results() == [link.place] && restored.archive.saved.isEmpty)
      assert(!fm.fileExists(atPath: view.file.path))
      restored.toggleBookmark(link.place)
      assert(restored.results().isEmpty)
      lib.close()
      lib.open(link.place, Architecture.covers)
      lib.changeView(1)
      assert(lib.active == view)
      lib.next(1)
      assert(lib.active == Architecture.covers[1])
      lib.archive.spots[view.id] = CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
      lib.archive.notes[view.workID] = "Building note"
      assert(lib.annotations([view.id]) == [view] && lib.annotations([view.workID]) == [link.place])
      lib.close()
      for course in [Course.connections, Course.architecture] {
        for stop in course.lessons { assert(lib.record(stop.workID)?.valid == true) }
      }
      lib.start(Course.architecture, at: 0)
      lib.next(1)
      assert(lib.active?.workID == link.place.workID && lib.active?.id != link.place.id)
      lib.comparePreviousStop()
      assert(lib.pair == link.place && lib.pair?.id != lib.active?.id)
      assert(Library().progress(Course.architecture).index == 1)
      lib.learn(false)
      lib.next(1)
      assert(lib.pair == nil && !lib.panel && lib.active?.id == "photo-28409503")
      lib.close()
      print("Architecture, credits, bookmarks, migration, view navigation and connections passed.")
    }
  }
#endif
