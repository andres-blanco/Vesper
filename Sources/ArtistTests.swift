#if DEBUG
  import Foundation

  enum ArtistTests {
    private actor Provider {
      var calls = [String: Int]()
      func fetch(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url!
        let host = url.host!
        calls[host, default: 0] += 1
        let response = HTTPURLResponse(
          url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        let data: String
        switch host {
        case "www.wikidata.org":
          if calls[host] == 1 { throw URLError(.networkConnectionLost) }
          data = """
            {"search":[{"id":"Q203828","label":"Gustave Moreau","description":"French painter (1826–1898)"},
            {"id":"Q11","label":"Gustave Moreau","description":"painting by another painter"}]}
            """
        case "query.wikidata.org":
          if url.absoluteString.contains("Impressionism") {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.first { $0.name == "query" }!.value!
            assert(query.contains("?work wdt:P135 ?movement"))
            let rows = (1...41).map { i in
              """
              {"work":{"value":"http://www.wikidata.org/entity/Q\(i)"},"workLabel":{"value":"Work \(i)"},"artistLabel":{"value":"Test artist"},"image":{"value":"http://commons.wikimedia.org/wiki/Special:FilePath/Art%20\(i).jpg"}}
              """
            }
            data = #"{"results":{"bindings":[\#(rows.joined(separator: ","))]}}"#
            break
          }
          assert(url.absoluteString.contains("Q203828"))
          let rows = (1...41).map { index in
            """
            {"work":{"value":"http://www.wikidata.org/entity/Q\(index)"},"workLabel":{"value":"Picture \(index)"},"image":{"value":"http://commons.wikimedia.org/wiki/Special:FilePath/Art%20\(index).jpg"},"date":{"value":"1876-01-01"}}
            """
          }
          data = #"{"results":{"bindings":[\#(rows.joined(separator: ","))]}}"#
        case "commons.wikimedia.org":
          let pages = (1...5).map { index in
            let license = index == 2 ? "CC BY" : "Public domain"
            let host = index == 3 ? "test.invalid" : "upload.wikimedia.org"
            let width = index == 4 ? 100 : 1000
            let image = index == 5 ? 1 : index
            return """
              {"title":"File:Art \(index).jpg","imageinfo":[{"size":320000,"width":\(width),"height":1300,
              "mime":"image/jpeg","url":"https://\(host)/full/\(image).jpg?utm_source=test",
              "descriptionurl":"https://commons.wikimedia.org/wiki/File:Art_\(index).jpg",
              "thumburl":"https://thumb.wikimedia.org/preview/\(image).jpg",
              "extmetadata":{"LicenseShortName":{"value":"\(license)"}}}]}
              """
          }
          data = #"{"query":{"pages":[\#(pages.joined(separator: ","))]}}"#
        case "openaccess-api.clevelandart.org":
          if calls[host] == 1 { throw URLError(.notConnectedToInternet) }
          data = """
            {"info":{"total":1},"data":[{"id":99999999,"title":"Watercolor","type":"Drawing","share_license_status":"CC0",
            "url":"https://clevelandart.org/art/123","creators":[{"role":"artist","description":"Gustave Moreau (French)"}],
            "images":{"print":{"url":"https://openaccess-cdn.clevelandart.org/print.jpg","width":"1200","height":"1500"},
            "web":{"url":"https://openaccess-cdn.clevelandart.org/web.jpg"}}}]}
            """
        case "collectionapi.metmuseum.org":
          if url.lastPathComponent == "search" {
            data = #"{"total":3,"objectIDs":[437153,99999992,99999993]}"#
          } else {
            let id = url.lastPathComponent
            assert(id != "437153")
            let prefix = id == "99999992" ? "After?" : ""
            data = """
              {"objectID":\(id),"artistDisplayName":"Gustave Moreau","artistPrefix":"\(prefix)","isPublicDomain":true,
              "objectName":"Painting","title":"Canvas","primaryImage":"https://images.metmuseum.org/original/image.jpg",
              "primaryImageSmall":"https://images.metmuseum.org/web-large/image.jpg"}
              """
          }
        default: fatalError("Discovery should only request metadata")
        }
        return (Data(data.utf8), response)
      }
    }

    @MainActor private static func checkExploration(_ lib: Library) {
      let bouquet = lib.record("437378")!
      let recent = ["437153", "435683", "436535", "436819"]
      lib.archive.recent = recent
      let examples = lib.feature + lib.buildings + [lib.record("437377")!]
      for anchor in examples {
        let choices = lib.explorationQueue(for: anchor)
        let creators = Set(choices.map { ArtistDiscovery.fold($0.artist) })
        assert(choices.count >= 6 && creators.count == choices.count)
        assert(!creators.contains(ArtistDiscovery.fold(anchor.artist)))
        assert(choices.allSatisfy {
          $0.workID != anchor.workID && !recent.contains($0.id)
            && ($0.building == nil) == (anchor.building == nil)
        })
      }
      lib.archive.rememberHistory = false
      let matches = lib.explorationQueue(for: bouquet)
      assert(matches.contains { $0.id == "436819" })
      assert(matches.prefix(3).allSatisfy { lib.connection($0, to: bouquet).0 > 0 })
      let artists = matches.prefix(3).map(\.artist).joined(separator: ", ")
      print("Keep exploring for \(bouquet.title): \(artists)")
    }

    @MainActor static func checkProfile(_ lib: Library) async {
      lib.switchSection("Explore")
      lib.query = "xul solar"
      assert(lib.artistProfiles(matching: lib.query) == [.xulSolar])
      let match = ArtistMatch.xulSolar
      lib.artistDiscovery = ArtistDiscovery { request in
        let url = request.url!
        let json: String
        switch url.host {
        case "query.wikidata.org": json = #"{"results":{"bindings":[]}}"#
        case "openaccess-api.clevelandart.org": json = #"{"info":{"total":0},"data":[]}"#
        case "collectionapi.metmuseum.org":
          if url.lastPathComponent == "search" {
            json = #"{"total":4,"objectIDs":[851784,851785,851785,99999998]}"#
          } else {
            let id = url.lastPathComponent
            let artist = id == "99999998" ? "Another artist" : match.label
            let title = id == "851784" ? "Sol" : "Sólo mando"
            json = """
              {"objectID":\(id),"isPublicDomain":false,"title":"\(title)","objectDate":"ca. 1920",
              "artistDisplayName":"\(artist)","objectName":"Drawing","primaryImage":"","primaryImageSmall":""}
              """
          }
        default: fatalError("Profile lookup should request only collection metadata")
        }
        return (Data(json.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
      }
      lib.browse(.artist(match.label), match: match)
      await lib.artistTask?.value
      let page = lib.artistGallery!
      assert(page.failed.isEmpty && !page.loading && !page.more)
      assert(page.bio == match.description && lib.results().isEmpty)
      assert(page.metRecords.map(\.title) == ["Sol", "Sólo mando"])
      assert(page.records(matching: "solo 1920").map(\.id) == [851785])
      assert(page.metRecords[0].url.absoluteString == "https://www.metmuseum.org/art/collection/search/851784")
      lib.backToArtists()
      assert(lib.artistProfiles(matching: lib.query) == [match])
      lib.browse(.artist(match.label), match: match)
      assert(lib.artistTask == nil && lib.artistGallery?.metRecords.count == 2)
    }

    @MainActor static func run() async throws {
      let provider = Provider()
      let lib = Library()
      lib.artistDiscovery = ArtistDiscovery { try await provider.fetch($0) }
      lib.browse(.artists)
      lib.query = "Moreau"
      lib.byArtist("Gustave Moreau")
      let base = lib.results().count
      await lib.artistTask?.value
      assert(lib.artistGallery?.failed == [.cleveland])
      assert(lib.artistGallery?.metRecords.isEmpty == true)
      assert(lib.results().count == base + 2 && lib.artistGallery?.more == true)
      lib.findWorks(retry: true)
      await lib.artistTask?.value
      assert(lib.artistGallery?.failed.isEmpty == true && lib.results().count == base + 3)
      let item = lib.results().first { $0.id == "wd-Q1" }!
      assert(lib.results().allSatisfy(\.valid))
      let preview = try await Pictures.shared.remote(item, small: true)
      let full = try await Pictures.shared.remote(item, small: false)
      assert(preview.path == "/preview/1.jpg" && full.path == "/full/1.jpg" && full.query == nil)
      assert(lib.artistGallery?.offsets == [.world: 40])
      lib.findWorks()
      await lib.artistTask?.value
      assert(lib.results().count == base + 3 && lib.artistGallery?.offsets == [.world: 80])
      let before = await provider.calls
      assert(before["www.wikidata.org"] == 2 && before["collectionapi.metmuseum.org"] == 3)
      lib.backToArtists()
      assert(lib.query == "Moreau")
      lib.byArtist("Gustave Moreau")
      assert(lib.artistTask == nil && lib.results().count == base + 3)
      lib.query = "1876 picture"
      assert(lib.results() == [item])
      lib.open(item, lib.results())
      assert(Library().resolve(item.id) == item)
      lib.archive.notes[item.id] = "Remember this"
      lib.archive.recent = []
      lib.write()
      assert(Library().annotations([item.id]) == [item])
      lib.archive.notes[item.id] = nil
      lib.write()
      assert(Library().resolve(item.id) == nil)
      lib.byArtist("Unidentified artist")
      assert(lib.artistTask == nil)
      lib.byArtist("Another Artist")
      let task = lib.artistTask
      lib.switchSection("Collection")
      await task?.value
      assert(lib.artistGallery == nil)
      checkExploration(lib)
      lib.browse(.movement("Impressionism"))
      let original = lib.results().count
      lib.findMovementWorks()
      await lib.movementTask?.value
      assert(lib.results().count == original + 1 && lib.movementPage.offset == 40)
      assert(lib.results().last?.artist == "Test artist")
      lib.findMovementWorks()
      await lib.movementTask?.value
      assert(lib.results().count == original + 1 && lib.movementPage.emptyPage)
      lib.findMovementWorks()
      let movementTask = lib.movementTask
      lib.browse(.movement("Cubism"))
      await movementTask?.value
      assert(lib.movementPage.works.isEmpty && lib.movementPage.offset == 0)
    }
  }
#endif
