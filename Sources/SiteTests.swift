#if DEBUG
  import Foundation

  @MainActor enum SiteTests {
    private actor Provider {
      var requests = 0
      var subject = ""
      func fetch(_ request: URLRequest) throws -> (Data, URLResponse) {
        requests += 1
        let url = request.url!
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
        func param(_ key: String) -> String { query.first { $0.name == key }!.value! }
        let data: String
        switch url.host {
        case "www.wikidata.org":
          subject = param("search").lowercased()
          data = """
            {"search":[
            {"id":"Q11","label":"Salamone","description":"family name"},
            {"id":"Q5483918","label":"Francisco Salamone","description":"Argentine architect"},
            {"id":"Q12","label":"La Boca","description":"board game"},
            {"id":"Q690649","label":"La Boca","description":"neighborhood of Buenos Aires, Argentina"},
            {"id":"Q901","label":"Testport","description":"town in Spain"},
            {"id":"Q14","label":"La Boca","description":"village in Chile"},
            {"id":"Q15","label":"La Bombonera","description":"football stadium in the city of Buenos Aires"}]}
            """
        case "query.wikidata.org":
          let q = param("query")
          if q.contains("wdt:P180") {
            assert(q.contains("wdt:P1071 ?origin") && q.contains("?origin wdt:P625"))
            assert(q.contains("wd:Q901") && q.contains("wd:Q40"))
            data = """
              {"results":{"bindings":[{"work":{"value":"http://www.wikidata.org/entity/Q951"},
              "workLabel":{"value":"The port"},"artistLabel":{"value":"Test Painter"},
              "originLabel":{"value":"Paris"},"originPoint":{"value":"Point(2.35 48.85)"},
              "placeLabel":{"value":"Testport"},"kindLabel":{"value":"painting"},
              "image":{"value":"http://commons.wikimedia.org/wiki/Special:FilePath/View50.jpg"}}]}}
              """
            break
          }
          assert(q.contains("?work wdt:P625 ?point"))
          let base: Int
          switch subject {
          case "salamone":
            assert(q.contains("wdt:P84 wd:Q5483918"))
            base = 10
          case "la boca":
            assert(q.contains("(wdt:P131|wdt:P276) wd:Q690649"))
            base = 20
          case "testport": base = 40
          case "la bombonera":
            assert(q.contains("VALUES ?work { wd:Q15 }"))
            base = 30
          default: fatalError("Unexpected name " + subject)
          }
          let rows = (0...5).map { offset in
            let id = base == 30 ? 15 : base + max(0, offset - 1)
            let kind = offset == 5 ? "sports club" : "building"
            return """
              {"work":{"value":"http://www.wikidata.org/entity/Q\(id)"},"workLabel":{"value":"Site \(id)"},
              "point":{"value":"Point(-58.36 -34.64)"},
              "kindLabel":{"value":"\(kind)"},"image":{"value":"http://commons.wikimedia.org/wiki/Special:FilePath/View\(base+offset).jpg"}}
              """
          }
          data = #"{"results":{"bindings":[\#(rows.joined(separator: ","))]}}"#
        case "commons.wikimedia.org":
          let pages = param("titles").split(separator: "|").map { file in
            let id = Int(file.dropFirst(9).dropLast(4))!
            assert(id != 25)
            let host = id % 10 == 2 ? "untrusted.example" : "upload.wikimedia.org"
            let license =
              id == 50 ? "Public domain" : id % 10 == 3 ? "CC BY-NC 4.0" : "CC BY-SA 4.0"
            let author = id % 10 >= 4 ? "" : "<b>Test photographer</b>"
            return """
              {"pageid":\(900_000_000+id),"title":"\(file)","imageinfo":[{"size":300000,"width":1500,"height":1000,"mime":"image/jpeg",
              "url":"https://\(host)/wikipedia/commons/a/ab/View\(id).jpg",
              "thumburl":"https://thumb.wikimedia.org/wikipedia/commons/thumb/a/ab/View\(id).jpg/960px-View\(id).jpg",
              "descriptionurl":"https://commons.wikimedia.org/wiki/\(file)",
              "extmetadata":{"LicenseShortName":{"value":"\(license)"},"Artist":{"value":"\(author)"},
              "LicenseUrl":{"value":"https://creativecommons.org/licenses/by-sa/4.0/"}}}]}
              """
          }
          data = #"{"query":{"pages":[\#(pages.joined(separator: ","))]}}"#
        default: fatalError("Site discovery must only fetch metadata")
        }
        return (
          Data(data.utf8),
          HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        )
      }
    }

    static func run(_ lib: Library, guide: Guide) async throws {
      let provider = Provider()
      lib.artistDiscovery = ArtistDiscovery { try await provider.fetch($0) }
      assert(SiteSubject.nameCandidate("Light in painting and architecture") == nil)
      assert(SiteSubject.nameCandidate("My personal preferences") == nil)
      assert(SiteSubject.nameCandidate("Teach me about Francisco Salamone") == "Francisco Salamone")
      assert(SiteSubject.nameCandidate("Arquitectura de La Boca") == "La Boca")
      assert(SiteSubject.nameCandidate("Plaza de Mayo") == "Plaza de Mayo")
      assert(SiteSubject.nameCandidate("La Boca architecture") == "La Boca")
      let homonyms = [
        "beachfront neighborhood in Los Angeles, California, USA", "capital city of Veneto, Italy",
      ].enumerated().compactMap {
        SiteSubject(
          ArtistMatch(
            id: "Q" + String($0.offset + 1), label: "Venice", description: $0.element, match: nil))
      }
      assert(SiteSubject.preferred(homonyms, for: "venice")?.id == "Q2")
      assert(SiteSubject.preferred(homonyms, for: "Venice, California")?.id == "Q1")
      assert(
        PlacePrompt("Venice, California architecture and painters")?.name == "venice, california")
      let choices = try await lib.artistDiscovery.siteSubjects("La Boca, Buenos Aires")
      assert(choices.map(\.id) == ["Q690649"])
      let architect = try await guide.tourCandidates(
        "salamone", library: lib, discipline: .all, used: [])
      assert(architect.count == 1 && architect[0].artist == "Francisco Salamone")
      let area = try await guide.tourCandidates(
        "Show me the architecture of La Boca", library: lib, discipline: .architecture, used: [])
      assert(area.count == 1 && area[0].building?.city == "La Boca")
      assert(area[0].mapPlace?.longitude == -58.36 && area[0].mapPlace?.latitude == -34.64)
      assert(area[0].photo?.credit == "Test photographer" && area[0].valid)
      assert(
        area[0].building?.views.count == 2 && area[0].photo?.original != area[0].photo?.preview)
      let landmark = try await guide.tourCandidates(
        "La Bombonera", library: lib, discipline: .architecture, used: [])
      assert(landmark.count == 1 && landmark[0].workID == "site-Q15")
      let count = await provider.requests
      assert(count == 10)
      assert(PlacePrompt("Light in painting and architecture") == nil)
      assert(PlacePrompt("La Boca architecture and painters")?.name == "la boca")
      assert(PlacePrompt("Venice architecture and painters")?.name == "venice")
      assert(!lib.courses.contains { $0.id == "la-boca-river-to-street" })
      let mixed = try await guide.tourCandidates(
        "Testport art and architecture", library: lib, discipline: .all, used: [])
      assert(mixed.count == 2 && mixed[0].building != nil && mixed[1].artist == "Test Painter")
      let tour = try await save(
        mixed, lib: lib, guide: guide, prompt: "Testport art and architecture")
      let reopen = Library()
      reopen.start(tour, at: 1)
      assert(reopen.active == mixed[1] && reopen.active?.tags.contains("Depicts Testport") == true)
      assert(reopen.active?.mapPlace?.name == "Paris")
      reopen.showWorldMap()
      let mapped = reopen.results()
      assert(mapped.contains(mixed[1]) && mapped.contains(area[0]))
      do {
        _ = try await save(
          [mixed[0]], lib: lib, guide: guide, prompt: "Testport art and architecture")
        assertionFailure("A single discipline cannot stand in for a mixed tour")
      } catch { assert(error.localizedDescription.contains("both buildings and artworks")) }
      lib.showSites(choices[0])
      assert(lib.results() == area)
      lib.browse(.all)
      lib.query = "la boca"
      assert(lib.results().contains(area[0]))
      lib.toggleBookmark(area[0])
      let saved = try await save(area, lib: lib, guide: guide)
      let restored = Library()
      restored.artistDiscovery = ArtistDiscovery { _ in fatalError("Use cached metadata") }
      let cached = try await guide.tourCandidates(
        "La Boca, Buenos Aires", library: restored, discipline: .all, used: [area[0].id])
      assert(cached == area && restored.courses.contains { $0.id == saved.id })
      assert(restored.archive.bookmarks?.contains(area[0].workID) == true)
      restored.start(saved, at: 0)
      assert(restored.active == area.first)
      restored.changeView(1)
      assert(restored.active?.photo == area[0].building?.views.last)
      let painting = try await guide.tourCandidates(
        "La Boca", library: restored, discipline: .painting, used: [], routeID: "Q690649")
      assert(painting.allSatisfy { $0.building == nil })
      do {
        _ = try await guide.resolveTour("{}", prompt: "La Boca", candidates: area, lib: restored)
        assertionFailure("Invalid guide response")
      } catch { assert(error.localizedDescription.contains("Online discoveries")) }
    }

    static func save(_ works: [Work], lib: Library, guide: Guide, prompt: String = "Test")
      async throws -> Course
    {
      let lessons = works.prefix(4).map { Lesson($0.id, $0.title, "Look", "Context", "Question") }
      let response = Course(
        id: "fixture", title: works.first!.title, introduction: "Intro", lessons: lessons,
        takeaway: "Summary")
      let reply = String(decoding: try JSONEncoder().encode(response), as: UTF8.self)
      return try await guide.resolveTour(reply, prompt: prompt, candidates: works, lib: lib)
    }
  }
#endif
