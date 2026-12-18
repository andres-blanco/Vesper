#if DEBUG
  import Foundation

  enum TourSelectionTests {
    @MainActor static func run() async {
      let library = Library()
      library.archive = Archive()
      assert(library.priorTourWorks.isEmpty)
      let journey = library.makeJourney(Taste())
      library.archive.journey = journey
      library.archive.tourProgress = [
        journey.id: TourProgress(index: 7, complete: true),
        Course.history.id: TourProgress(index: 1),
      ]
      let viewed = Set(journey.lessons.map(\.workID)).union(["435728", "435809"])
      assert(library.priorTourWorks == viewed)
      library.archive.recent = ["klee"]
      library.archive.understood = ["437383"]
      let broad = await TourSelection.candidates(
        for: "A history of art movements", excluding: library.priorTourWorks)
      assert(broad.filter { !$0.featured }.count >= 48)
      assert(Set(broad.map(\.id)).count == broad.count)
      assert(library.priorTourWorks.isDisjoint(with: broad.map(\.id)))

      let topic = "Landscapes"
      let first = await TourSelection.candidates(for: topic, excluding: library.priorTourWorks)
      assert(first.count == 96 && first.allSatisfy { Catalog.terms[$0.id]!.contains("landscapes") })
      let lessons = first.prefix(8).map { Lesson($0.id, "Stop", "Look", "Context", "Question") }
      library.archive.courses = [
        Course(
          id: "custom", title: topic, introduction: "", lessons: lessons, takeaway: "",
          prompt: topic)
      ]
      let used = library.priorTourWorks.union(["nga-486", "nga-487", "nga-488"])
      assert(used.isSuperset(of: lessons.map(\.workID) + ["klee", "437383"]))
      let next = await TourSelection.candidates(for: topic, excluding: used)
      assert(next.count == first.count && used.isDisjoint(with: next.map(\.id)))

      let monet = Set(Catalog.feature.filter { $0.artist == "Claude Monet" }.map(\.id))
      let movement = await TourSelection.candidates(for: "Impressionism", excluding: monet)
      assert(movement.contains { !$0.featured && $0.artist == "Claude Monet" })
      assert(monet.isDisjoint(with: movement.map(\.id)))
      let priorMonet = monet.union(["nga-66433"])  // Includes Renoir’s portrait of Monet.
      let artist = await TourSelection.candidates(for: "Claude Monet", excluding: priorMonet)
      assert(
        artist.first?.artist == "Claude Monet" && priorMonet.isDisjoint(with: artist.map(\.id)))
      let named = await TourSelection.candidates(for: "Explain Fish Magic", excluding: used)
      assert(named.first?.id == "klee")
      let scarce = Set(["tanguy"])
      let surreal = await TourSelection.candidates(
        for: "Surrealism for beginners", excluding: scarce)
      assert(scarce.intersection(surreal.map(\.id)).count == 1)
      let fresh = await TourSelection.candidates(for: "Surrealism", excluding: [])
      assert(fresh.first?.id == "tanguy" && !fresh.contains { $0.id == "palais" || $0.id == "sun" })
    }
  }
#endif
