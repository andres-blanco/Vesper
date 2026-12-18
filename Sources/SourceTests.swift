#if DEBUG
  import Foundation

  @MainActor enum SourceTests {
    private actor Server {
      let data: Data
      var requests = [URL]()
      init(_ data: Data) { self.data = data }
      func fetch(_ request: URLRequest) -> (Data, URLResponse) {
        let url = request.url!
        requests.append(url)
        return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
      }
    }

    static func run(_ lib: Library) async throws {
      let json = """
        {"version":1,"id":"studio","name":"Example Studio","artist":"Example Painter",
         "tags":["Argentina"],"works":[
          {"id":"one","title":"Árbol de papel","year":"1925","movement":"Cubism",
           "image":"https://art.example.org/full.jpg","preview":"https://art.example.org/thumb.jpg",
           "credit":{"name":"Example Photographer","license":"CC BY 4.0","terms":"https://example.org/license"},
           "views":[{"image":"https://art.example.org/back.tif"}]},
          {"id":"two","title":"Árbol de papel","year":"1925","image":"https://art.example.org/second.jpg"}
         ]}
        """
      let file = home.appendingPathComponent("Example.json")
      try Data(json.utf8).write(to: file)
      let source = try SourceFile.read(file)
      func decode(_ text: String) throws -> SourceFile {
        try JSONDecoder().decode(SourceFile.self, from: Data(text.utf8))
      }
      for (old, new) in [("https://example.org/license", "file:///license"), ("studio", "../bad"), ("two", "one"), ("two", "ONE"), ("https:", "http:"),
        ("art.example.org", "127.0.0.1"), ("art.example.org", "user@art.example.org"),
        ("art.example.org", "localhost"), ("art.example.org", "art.example.org:8080")] {
        let bad = try decode(json.replacingOccurrences(of: old, with: new))
        do { _ = try bad.records(); assertionFailure("Invalid catalog accepted") } catch {}
      }
      let tour = Course(id: "source-studio-trip", title: "A visit", introduction: "Intro",
        lessons: [Lesson("studio-one-0", "Stop", "Look", "Context", "Question")], takeaway: "End")
      var object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
      object["tours"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode([tour]))
      let withTour = String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
      _ = try decode(withTour).records()
      for invalid in [withTour.replacingOccurrences(of: "studio-one-0", with: "another-one-0"),
                      withTour.replacingOccurrences(of: "source-studio-trip", with: "history")] {
        do { _ = try decode(invalid).records(); assertionFailure("Invalid tour accepted") } catch {}
      }
      lib.switchSection("Explore")
      lib.query = "Example Painter"
      let original = GallerySearch(lib)
      assert(lib.sources.files.isEmpty && original.matches().isEmpty)
      try await lib.updateSources([source])
      let works = lib.results()
      assert(works.count == 2 && GallerySearch(lib) != original)
      let work = works[0]
      assert(work.views.last?.imported?.credit?.name == "Example Photographer")
      assert(work.views.count == 2 && work.views.last!.file.pathExtension == "tif")
      assert(lib.record(work.views[1].id) == work.views[1])
      assert(ArtistGallery(name: work.artist, match: nil, local: works).works == works)
      assert(lib.sources.index.groups[.place("Argentina")]!.contains(work))
      assert(lib.sources.index.groups[.movement("Cubism")]!.contains(work))
      lib.query = "arbol 1925"
      assert(lib.results().contains(work))
      lib.toggleBookmark(work.views[1])
      lib.open(work, works)
      lib.changeView(1)
      assert(lib.active == work.views[1])
      lib.close()
      let other = try decode(json.replacingOccurrences(of: "studio", with: "prints")
        .replacingOccurrences(of: "Example Studio", with: "Example Prints"))
      try await lib.updateSources([source, other])
      do { try await lib.updateSources([source, source]); assertionFailure() } catch {}
      let restored = Library()
      assert(restored.sources.files.count == 2 && restored.archive.bookmarks == [work.id])
      assert(restored.record("prints-one-0") != nil && restored.record(work.id) == work)

      let image = try Data(contentsOf: lib.feature[0].cover!)
      let server = Server(image)
      let pictures = Pictures(images: MuseumImages { await server.fetch($0) })
      pictures.sources = lib.sources
      _ = try await pictures.thumb(work, size: 200)
      _ = try await pictures.thumb(work, size: 200)
      _ = try await pictures.original(work)
      try await pictures.save(work)
      let requests = await server.requests
      assert(requests == [URL(string: work.row[11])!, work.originalURL!])
      // Without a separate preview, the thumbnail and viewer share one download.
      _ = try await pictures.thumb(works[1], size: 80)
      _ = try await pictures.original(works[1])
      let allRequests = await server.requests
      assert(allRequests.count == 3)
      let replacement = try decode(json.replacingOccurrences(of: "second.jpg", with: "new.jpg"))
      lib.open(works[1], works)
      try await lib.updateSources([replacement, other])
      let updated = lib.record(works[1].id)!
      assert(lib.active == updated && updated.originalURL?.lastPathComponent == "new.jpg")
      assert(updated.imageCacheKey != works[1].imageCacheKey)
      let stale = try? await Pictures.shared.remote(works[1], small: false)
      assert(stale == nil)
      lib.archive.saved = [work]
      lib.write()
      try await lib.updateSources([other])
      assert(lib.active == nil && lib.record(work.id) == nil && lib.resolve(work.id) == work)
      assert(lib.availableViews(work) == [work])
      let missing = try? await Pictures.shared.remote(work.views[1], small: false)
      assert(missing == nil)
      let saved = try await Pictures().bytes(work)
      assert(saved == image && Library().archive.saved == [work])
      if let path = ProcessInfo.processInfo.environment["VESPER_VERIFY_CATALOG"] {
        let file = try SourceFile.read(URL(fileURLWithPath: path))
        let records = try file.records()
        for entry in file.works where CatalogExclusions.ids.contains(entry.id) {
          assert(Catalog.records[entry.id] == nil)
          if entry.image.host == "upload.wikimedia.org" { assert(CatalogExclusions.excludes(entry.image)) }
        }
        try await lib.updateSources([file])
        for tour in file.tours ?? [] {
          assert(Library().courses.contains { $0.id == tour.id })
          for (index, lesson) in tour.lessons.enumerated() {
            lib.start(tour, at: index)
            assert(lib.active?.id == lesson.workID && lib.active?.fromSourceFile == true)
          }
          lib.close()
        }
        lib.switchSection("Explore")
        for (artist, works) in Dictionary(grouping: records, by: \.artist) {
          lib.query = artist
          let results = try await GallerySearch(lib).results()
          assert(works.allSatisfy { $0.valid && results.works.contains($0) })
          print("Found \(works.count) works by \(artist)")
        }
        try await lib.updateSources([])
        for tour in file.tours ?? [] {
          assert(!lib.courses.contains { $0.id == tour.id })
        }
      }
      print("Source validation, multiple catalogs, indexing, views, search, caching, saving, replacement, removal and reload passed.")
    }
  }
#endif
