#if DEBUG
  import Foundation

  @MainActor enum GallerySearchTests {
    static func run() async throws {
      let lib = Library()
      lib.archive = Archive()
      lib.archive.rememberHistory = false
      lib.discipline = .all
      lib.switchSection("Explore")

      let mexico = CatalogIndex.shared.groups[.place("Mexico")] ?? []
      for (query, id) in [("jose maria velasco", "commons-23608395"), ("Posada", "372097"), ("Posada", "cma-161744")] {
        lib.query = query
        let results = try await GallerySearch(lib).results()
        assert(results.works.contains { $0.id == id } && mexico.contains { $0.id == id })
      }

      lib.query = "Mo"
      let partial = GallerySearch(lib)
      let pending = Task { try await partial.results() }
      lib.query = "MóReAu"
      pending.cancel()
      do {
        _ = try await pending.value
        assertionFailure("A cancelled search returned results")
      } catch is CancellationError {}

      let request = GallerySearch(lib)
      lib.query = ""
      let moreau = try await request.results()
      assert(moreau.links.contains("Gustave Moreau"))
      assert(moreau.works.contains { $0.id == "437153" })
      let cleared = try await GallerySearch(lib).results()
      assert(cleared.works == Catalog.mixed && cleared.links.isEmpty)

      lib.browse(.artists)
      lib.query = "gustave moreau"
      let artists = try await GallerySearch(lib).results()
      assert(artists.creators.map(\.artist) == ["Gustave Moreau"])
      assert(artists.works.allSatisfy { $0.artist == "Gustave Moreau" })

      lib.switchSection("Explore")
      lib.discipline = .painting
      lib.query = "Monet"
      let timeline = try await GallerySearch(lib, timeline: true).results()
      let years = timeline.works.compactMap { CatalogIndex.shared.years[$0.id] }
      assert(years.count > 1 && years == years.sorted())

      lib.switchSection("Collection")
      lib.query = "Monet"
      let emptyShelf = GallerySearch(lib)
      lib.archive.saved = [timeline.works[0]]
      let saved = GallerySearch(lib)
      assert(emptyShelf != saved)
      let collection = try await saved.results()
      assert(collection.works == lib.archive.saved && collection.links.isEmpty)
    }
  }
#endif
