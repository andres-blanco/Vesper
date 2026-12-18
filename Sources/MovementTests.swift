#if DEBUG
  import Foundation

  @MainActor enum MovementTests {
    static func run(_ lib: Library) async throws {
      let galleries = MovementCatalog.galleries
      let primary = galleries.values.flatMap(\.primary)
      let ids = Set(primary)
      assert(ids.count == primary.count && ids.count >= 18_000)
      for (name, gallery) in galleries {
        let members = gallery.primary + gallery.also
        assert(Set(members).count == members.count && members.contains(gallery.cover))
        assert(ids.isSuperset(of: members))
        for id in gallery.primary { assert(lib.record(id)?.movement == name, "Missing \(name) work \(id)") }
        for id in gallery.also { assert(lib.record(id)?.otherMovements.contains(name) == true) }
        let works = CatalogIndex.shared.groups[.movement(name)] ?? []
        assert(Set(works.filter { $0.building == nil }.map(\.id)) == Set(members))
      }
      assert(lib.record("nga-93047")?.movement == "Modernism")
      assert(lib.record("nga-164936")?.movement == "Cubism")
      assert(lib.record("nga-164936")?.otherMovements.contains("Modernism") == true)
      assert(lib.record("klee")?.otherMovements.contains("Bauhaus") == true)
      assert(lib.record("451727")?.movement == "Islamic calligraphy")
      assert(lib.record("73134")?.movement == "Chaekgeori")
      assert(lib.record("sia-65642078820075009")?.movement == "Edo painting")
      assert(lib.record("cma-93017")?.movement != "Abstraction")
      assert(lib.record("45434")?.movement == "Ukiyo-e")
      assert(galleries["Edo painting"]!.primary.allSatisfy {
        !lib.record($0)!.medium.localizedCaseInsensitiveContains("woodblock")
      })
      print("Classified", primary.count, "works,", MovementCatalog.additional.count, "cross-listed")
      assert(lib.record("485551")?.movement == "")
      assert(lib.record("nga-66428")?.movement == "")
      for discipline in Discipline.allCases {
        lib.discipline = discipline
        lib.browse(.movements)
        let cards = try await GallerySearch(lib).results().movements
        assert(!cards.isEmpty && Set(cards.map(\.name)).count == cards.count)
        assert(Set(cards.map { $0.cover.id }).count == cards.count)
        if discipline == .painting {
          let opening = cards.filter { MovementCatalog.featured.contains($0.name) }
          assert(opening.count == MovementCatalog.featured.count)
          assert(opening.allSatisfy { $0.cover.featured && $0.count >= MovementCatalog.highlightThreshold })
        }
        for card in cards {
          lib.browse(.movement(card.name))
          let works = lib.results()
          assert(works.first == card.cover && works.count == card.count)
          assert(Set(works.map(\.id)).count == works.count && works.allSatisfy(discipline.includes))
          assert(styles[card.name] != nil, "Missing intro: " + card.name)
          if discipline == .all {
            print(card.name, card.count)
            assert(!MovementCatalog.related(to: card.name, in: cards).isEmpty)
          }
        }
        print(discipline.rawValue, cards.count, "galleries,", cards.filter { $0.count < 3 }.count, "small")
      }
      lib.discipline = .all
      lib.browse(.movements)
      lib.browse(.movement("Symbolism"))
      assert(!lib.results().contains { $0.id == "sia-65642078820075009" })
      lib.browse(.movement("Abstraction"))
      assert(!lib.results().contains { $0.id == "340612" })
      assert(lib.results().contains { $0.id == "black" && $0.movement == "Suprematism" })
      lib.browse(.movement("De Stijl"))
      let sparse = try await GallerySearch(lib).results()
      assert(sparse.works.count == 2 && !sparse.comparisons.isEmpty)
      let visible = sparse.works + sparse.comparisons + sparse.movements.map(\.cover)
      assert(Set(visible.map(\.id)).count == visible.count)
      lib.browse(.movements)
      lib.query = "mórisot"
      let filtered = try await GallerySearch(lib).results()
      assert(filtered.movements.map(\.name) == ["Impressionism"])
      lib.browse(.movement("Impressionism"))
      let page = try await GallerySearch(lib).results()
      assert(page.works.count >= 200 && Set(page.works.prefix(5).map(\.artist)).count == 5)
      assert(page.movementArtists.contains("Berthe Morisot"))
      lib.query = "Morisot"
      let sorted = try await GallerySearch(lib, timeline: true).results()
      let dates = sorted.works.compactMap { CatalogIndex.shared.years[$0.id] }
      assert(dates.count > 1 && dates == dates.sorted())
      lib.byArtist("Berthe Morisot")
      lib.backToArtists()
      assert(lib.scope == .movement("Impressionism") && lib.query == "Morisot")
      lib.backToMovements()
      assert(lib.scope == .movements && lib.query == "mórisot")
    }
  }
#endif
