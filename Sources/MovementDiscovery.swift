import Foundation

extension ArtistDiscovery {
  // Fixed article identities resolve to Wikidata entities without interpreting
  // user input or accidentally choosing an artist, place or similarly named style.
  static let movementArticles = [
    "Abstraction": "Abstract_art", "American modernism": "American_modernism",
    "Baroque": "Baroque", "Bauhaus": "Bauhaus", "Constructivism": "Constructivism_(art)",
    "Cubism": "Cubism", "De Stijl": "De_Stijl", "Expressionism": "Expressionism",
    "Futurism": "Futurism", "Impressionism": "Impressionism", "Modernism": "Modernism",
    "Northern Renaissance": "Northern_Renaissance", "Orphism": "Orphism_(art)",
    "Post-Impressionism": "Post-Impressionism", "Realism": "Realism_(art_movement)",
    "Renaissance": "Renaissance", "Romanticism": "Romanticism", "Suprematism": "Suprematism",
    "Surrealism": "Surrealism", "Symbolism": "Symbolism_(arts)", "Ukiyo-e": "Ukiyo-e",
    "Vienna Secession": "Vienna_Secession",
  ]

  func movementPage(_ name: String, offset: Int) async throws -> Batch {
    guard let article = Self.movementArticles[name], offset >= 0 else { return Batch() }
    // Require a movement claim on the work itself. A P135 on its artist is insufficient.
    let query = """
      SELECT ?work ?workLabel ?image ?artistLabel ?kindLabel ?collectionLabel ?originLabel ?originPoint ?date ?met WHERE {
        { SELECT DISTINCT ?work ?image ?artist ?kind ?links WHERE {
          <https://en.wikipedia.org/wiki/\(article)> schema:about ?movement .
          VALUES ?kind { wd:Q3305213 wd:Q93184 wd:Q11060274 wd:Q134194 wd:Q8362 }
          ?work wdt:P135 ?movement; wdt:P31 ?kind; wdt:P170 ?artist; wdt:P18 ?image; wikibase:sitelinks ?links .
        } ORDER BY DESC(?links) ?work ?image ?artist ?kind LIMIT \(Self.pageSize + 1) OFFSET \(offset) }
        OPTIONAL { ?work wdt:P195 ?collection }
        OPTIONAL { ?work wdt:P1071 ?origin . ?origin wdt:P625 ?originPoint }
        OPTIONAL { ?work wdt:P571 ?date }
        OPTIONAL { ?work wdt:P3634 ?met }
        SERVICE wikibase:label { bd:serviceParam wikibase:language "en,fr,de,es,it,nl,ja,zh,ru,pt" . }
      } ORDER BY DESC(?links) ?work ?image ?artist ?kind
      """
    let response: Wikidata = try await request(
      "https://query.wikidata.org/sparql", ["query": query, "format": "json"])
    let records = response.results.bindings
    var seen = Set<String>()
    let rows = records.prefix(Self.pageSize).filter { row in
      guard let artist = row["artistLabel"]?.value, Self.eligible(artist), !Self.entity(artist),
        let work = row["work"]?.value else { return false }
      return seen.insert(work).inserted
    }
    let works = try await paintings(rows, artist: nil, bio: "", movement: name)
    return Batch(works: works, next: records.count > Self.pageSize ? offset + Self.pageSize : nil)
  }
}

struct MovementPage {
  var works = [Work]()
  var offset: Int? = 0
  var loading = false
  var failed = false
  var emptyPage = false

  mutating func merge(_ batch: ArtistDiscovery.Batch, local: [Work]) {
    let existing = local + works
    var ids = Set(existing.map(\.id))
    var images = Set(existing.compactMap { $0.originalURL?.path })
    func identity(_ w: Work) -> String {
      ArtistDiscovery.fold(w.artist) + "|" + ArtistDiscovery.fold(w.title) + "|" + w.year
    }
    var titles = Set(existing.map(identity))
    let additions = batch.works.filter { work in
      guard ids.insert(work.id).inserted, let path = work.originalURL?.path,
        images.insert(path).inserted else { return false }
      return titles.insert(identity(work)).inserted
    }
    works += additions
    offset = batch.next
    emptyPage = additions.isEmpty
  }
}

extension Library {
  func findMovementWorks() {
    guard let name = scope.movementName, discipline != .architecture,
      ArtistDiscovery.movementArticles[name] != nil, !movementPage.loading,
      let offset = movementPage.offset else { return }
    movementPage.loading = true
    movementPage.failed = false
    let discovery = artistDiscovery
    movementTask = Task {
      do {
        let batch = try await discovery.movementPage(name, offset: offset)
        guard !Task.isCancelled else { return }
        let local = sources.index.groups[.movement(name)] ?? []
        movementPage.merge(batch, local: local)
        filterLimit += ArtistDiscovery.pageSize
      } catch {
        guard !Task.isCancelled else { return }
        movementPage.failed = true
      }
      movementPage.loading = false
    }
  }
}
