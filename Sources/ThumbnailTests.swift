#if DEBUG
  import Foundation

  enum ThumbnailTests {
    private actor Museum {
      let jpeg: Data
      var calls = [String: Int]()
      var active = [String: Int]()
      var peak = 0
      var cooldown: ContinuousClock.Instant?

      init(_ jpeg: Data) { self.jpeg = jpeg }

      func fetch(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url!
        let host = url.host!
        let key = url.lastPathComponent
        assert(request.cachePolicy == .reloadIgnoringLocalCacheData)
        if host == "images.metmuseum.org", let cooldown { assert(ContinuousClock.now >= cooldown) }
        calls[key, default: 0] += 1
        let first = calls[key] == 1
        active[host, default: 0] += 1
        peak = max(peak, active[host]!)
        defer { active[host]! -= 1 }
        try await Task.sleep(for: .milliseconds(12))

        func response(_ status: Int, _ data: Data = Data(), wait: String? = nil) -> (
          Data, URLResponse
        ) {
          (
            data,
            HTTPURLResponse(
              url: url, statusCode: status, httpVersion: nil,
              headerFields: wait.map { ["Retry-After": $0] })!
          )
        }
        if first {
          switch key {
          case "37092": return response(503)
          case "37093", "37094.jpg": return response(200, Data("<html>busy</html>".utf8))
          case "37095.jpg": throw URLError(.timedOut)
          case "37096.jpg":
            cooldown = .now + .seconds(1)
            return response(429, wait: "1")
          default: break
          }
        }
        if key == "37132.jpg" { return response(404) }
        if key == "37133" { return response(200, Data(#"{"isPublicDomain":false}"#.utf8)) }
        if key == "37134.jpg" { throw URLError(.networkConnectionLost) }
        if key.hasSuffix(".jpg") { return response(200, jpeg) }
        assert(Int(key) != nil, "Thumbnail requested the original")
        let record =
          #"{"isPublicDomain":true,"primaryImage":"https://images.metmuseum.org/original","primaryImageSmall":"https://images.metmuseum.org/\#(key).jpg"}"#
        return response(200, Data(record.utf8))
      }

      func verify() {
        assert(peak == 4)
        for id in 37092...37131 {
          assert(calls[String(id)] == (id <= 37093 ? 2 : 1))
          assert(calls["\(id).jpg"] == ((37094...37096).contains(id) ? 2 : 1))
        }
        assert(calls["37132.jpg"] == 1 && calls["37133"] == 1 && calls["37133.jpg"] == nil)
        assert(calls["37134.jpg"] == 3)
      }
    }

    static func run(jpeg: Data) async throws {
      let source = URL(string: "https://images.metmuseum.org/test")!
      let commons = URL(string: "https://upload.wikimedia.org/example")!
      let metadata = URL(string: "https://collectionapi.metmuseum.org/test")!
      assert(MuseumEndpoint.allowsRedirect(from: commons, to: URL(string: "https://thumb.wikimedia.org/test")))
      assert(!MuseumEndpoint.allowsRedirect(from: source, to: metadata))
      let rejected = MuseumImages { _ in fatalError("Sent an untrusted request") }
      for bad in ["http://images.metmuseum.org/", "https://images.metmuseum.org.example.org/",
                  "https://images.metmuseum.org@localhost/", "https://user@images.metmuseum.org/",
                  "https://127.0.0.1/", "https://images.metmuseum.org:8443/", "file:///tmp/file"] {
        let url = URL(string: bad)!
        assert(!MuseumEndpoint.allowsRedirect(from: source, to: url))
        assert(!MuseumEndpoint.allowsRedirect(from: metadata, to: url))
        do { _ = try await rejected.image(url); assertionFailure() }
        catch let error as URLError { assert(error.code == .badURL) }
      }
      let redirected = MuseumImages { _ in
        (jpeg, HTTPURLResponse(url: URL(string: "https://example.org/test")!, statusCode: 200,
          httpVersion: nil, headerFields: nil)!)
      }
      do { _ = try await redirected.image(source); assertionFailure() }
      catch let error as URLError { assert(error.code == .badURL) }
      assert(CatalogExclusions.ids.isDisjoint(with: Catalog.records.keys))
      for work in Catalog.records.values {
        assert(!CatalogExclusions.excludes(work.originalURL))
      }
      var legacy = Archive()
      legacy.saved = [Work(row: ["photo-4496912"])]
      legacy.restoreCollection()
      assert(legacy.saved.first?.valid == true)
      let unavailable = Pictures(images: rejected)
      for work in [legacy.saved[0], Work(row: ["548355"] + Array(repeating: "", count: 8))] {
        for preview in [true, false] {
          let url = try? await unavailable.remote(work, small: preview)
          assert(url == nil)
        }
      }
      for work in Catalog.feature {
        assert(MuseumEndpoint.image.allows(work.featuredPreview))
        assert(work.featuredPreview != work.originalURL)
      }
      for work in Catalog.all where work.row.count > 11 {
        assert(MuseumEndpoint.image.allows(URL(string: work.row[9])))
        if !work.featured { assert(MuseumEndpoint.image.allows(URL(string: work.row[11]))) }
      }
      for view in Architecture.buildings.flatMap(\.views) {
        assert(MuseumEndpoint.image.allows(view.preview) && MuseumEndpoint.image.allows(view.original))
      }
      let museum = Museum(jpeg)
      let images = MuseumImages { try await museum.fetch($0) }
      let pictures = Pictures(images: images)
      func work(_ id: Int) -> Work {
        Work(row: [String(id)] + Array(repeating: "", count: 8))
      }
      try await withThrowingTaskGroup(of: Void.self) { group in
        // Start the burst once the client has received the 429. Otherwise an already
        // in-flight request can reach the mock before the client knows to pause.
        let limited = work(37096)
        group.addTask { _ = try await pictures.thumb(limited, size: 100) }
        let deadline = ContinuousClock.now + .seconds(3)
        while !(await images.isCoolingDown("images.metmuseum.org")) {
          guard ContinuousClock.now < deadline else { throw URLError(.timedOut) }
          try await Task.sleep(for: .milliseconds(5))
        }
        for id in Array(37092...37131) + [37092, 37093, 37131] where id != 37096 {
          let item = work(id)
          group.addTask {
            _ = try await pictures.thumb(item, size: 100)
          }
        }
        try await group.waitForAll()
      }
      for id in 37132...37134 {
        do {
          _ = try await pictures.thumb(work(id), size: 100)
          assertionFailure("Expected unavailable preview for \(id)")
        } catch {}
      }
      await museum.verify()
      // A thumbnail must fetch only the requested rendition, never sibling
      // views or the original. Bookmarking is covered by ArchitectureTests.
      let building = Architecture.data.buildings[0]
      let view = building.works.first { $0.cover == nil }!
      let preview = view.photo!.preview
      let client = Pictures(images: MuseumImages { request in
        assert(request.url == preview)
        return (jpeg, HTTPURLResponse(url: preview, statusCode: 200, httpVersion: nil, headerFields: nil)!)
      })
      _ = try await client.thumb(view, size: 140)
      assert(building.works.allSatisfy { !fm.fileExists(atPath: $0.file.path) })
    }
  }
#endif
