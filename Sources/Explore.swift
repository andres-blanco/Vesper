import Combine
import SwiftUI

let ink = Color(red: 0.067, green: 0.067, blue: 0.065)
let paper = Color(red: 0.96, green: 0.94, blue: 0.90)
let gold = Color(red: 0.86, green: 0.75, blue: 0.56)
let soft = paper.opacity(0.68)
let dim = Color.white.opacity(0.075)
let surface = Color(red: 0.102, green: 0.102, blue: 0.096)
func serif(_ n: CGFloat) -> Font { .system(size: n, weight: .regular, design: .serif) }
struct Kicker: View {
  var text: String
  init(_ text: String) { self.text = text }
  var body: some View {
    Text(text.uppercased()).font(.system(size: 10, weight: .medium)).tracking(1.65)
      .foregroundStyle(gold)
  }
}
struct Tool: View {
  let icon: String
  let hint: String
  var active: Bool = false
  var action: () -> Void
  @State private var hover = false
  init(_ i: String, _ h: String, _ active: Bool = false, action: @escaping () -> Void) {
    icon = i
    hint = h
    self.active = active
    self.action = action
  }
  var body: some View {
    Button(action: action) {
      Image(systemName: icon).font(.system(size: 15, weight: .regular)).frame(width: 34, height: 34)
        .foregroundStyle(active ? gold : paper.opacity(hover ? 1 : 0.8)).background(
          hover || active ? Color.white.opacity(0.12) : .clear, in: Circle()
        ).contentShape(Circle())
    }.buttonStyle(.plain).onHover { hover = $0 }.help(hint).accessibilityLabel(hint)
  }
}
struct Pill: View {
  var label: String
  var icon: String
  var primary: Bool = false
  var scale: CGFloat = 1
  var action: () -> Void
  @State private var hover = false
  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: icon)
        Text(label)
      }.font(.system(size: 13 * scale, weight: .medium))
        .padding(.horizontal, (primary ? 17 : 8) * scale).frame(height: 36 * scale).foregroundStyle(
          primary ? ink : paper
        )
        .background(
          primary ? (hover ? .white : paper) : Color.white.opacity(hover ? 0.08 : 0),
          in: Capsule()
        ).contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hover = $0 }
  }
}
struct Artwork: View {
  let w: Work
  var size = 700
  var fill = true
  var focal: CGFloat = 0.5
  var backdrop: Color = surface
  @State private var picture: CGImage?
  var retries: PassthroughSubject<Void, Never>? = nil
  @State private var failure: String?
  @State private var counter = 0
  var body: some View {
    GeometryReader { g in
      ZStack {
        backdrop
        if let picture {
          let excess = max(
            0, g.size.width * CGFloat(picture.height) / CGFloat(picture.width) - g.size.height)
          Image(decorative: picture, scale: 1).resizable().interpolation(.high).aspectRatio(
            contentMode: fill ? .fill : .fit
          )
          .offset(y: fill ? excess * (0.5 - focal) : 0)
          .frame(width: g.size.width, height: g.size.height).clipped()
        } else if let failure {
          if let retries {
            Button {
              retries.send()
            } label: {
              Label("Retry images", systemImage: "arrow.clockwise")
            }.buttonStyle(.plain).foregroundStyle(soft)
              .help(failure + " Retry all missing previews in this gallery.")
              .onReceive(retries) { counter += 1 }
          } else {
            Button {
              counter += 1
            } label: {
              Label("Retry image", systemImage: "arrow.clockwise")
            }.buttonStyle(.plain).foregroundStyle(soft).help(failure)
          }
        } else {
          ProgressView().controlSize(.small)
        }
      }.frame(width: g.size.width, height: g.size.height)
    }.task(id: "\(w.imageCacheKey)-\(size)-\(counter)") {
      failure = nil
      picture = nil
      do {
        // Let a fast scroll pass before starting a new network preview.
        if (w.photo != nil && w.cover == nil) || (w.external && Catalog.records[w.id] == nil) {
          try await Task.sleep(for: .milliseconds(120))
        }
        let im = try await Pictures.shared.thumb(w, size: size)
        try Task.checkCancellation()
        picture = im
      } catch { if !Task.isCancelled { failure = error.localizedDescription } }
    }
  }
}
struct SaveButton: View {
  @EnvironmentObject var lib: Library
  let w: Work
  var body: some View {
    if lib.pending.contains(w.id) {
      ProgressView().controlSize(.small).frame(width: 34, height: 34)
    } else {
      Tool(
        lib.has(w) ? "heart.fill" : "heart",
        lib.has(w) ? "Remove from collection (F)" : "Save original for offline viewing (F)",
        lib.has(w)
      ) { lib.collect(w) }
    }
  }
}
struct Tile: View {
  @EnvironmentObject var tv: TVSession
  @EnvironmentObject var lib: Library
  var w: Work
  var list: [Work]
  let retries: PassthroughSubject<Void, Never>
  @State var hover = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Artwork(w: w, fill: false, retries: retries).aspectRatio(w.proportion, contentMode: .fit)
        .clipShape(
          RoundedRectangle(cornerRadius: 9)
        )
        .overlay(alignment: .topTrailing) {
          if tv.selecting {
            let selected = tv.contains(w)
            Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
              .foregroundStyle(selected ? gold : paper).background(
                .black.opacity(0.65), in: Circle()
              )
              .padding(10)
          } else if hover || lib.has(w) {
            SaveButton(w: w).background(.black.opacity(0.64), in: Circle()).padding(9)
          }
        }
        .overlay(
          RoundedRectangle(cornerRadius: 9).strokeBorder(
            tv.selecting && tv.contains(w) ? gold : hover ? gold.opacity(0.58) : dim,
            lineWidth: tv.selecting && tv.contains(w) ? 2 : 1
          )
          .allowsHitTesting(false))
      VStack(alignment: .leading, spacing: 5) {
        Text(w.title).font(.system(size: 15, weight: .medium)).foregroundStyle(hover ? gold : paper)
        HStack(spacing: 0) {
          if lib.section == "Collection", let photo = w.photo {
            Text(photo.label)
          } else if w.artist == Building.uncredited {
            Text(w.medium.capitalized)
          } else if tv.selecting || lib.choosing {
            Text(w.artist)
          } else {
            ArtistName(name: w.artist)
          }
          if !w.year.isEmpty { Text("  ·  " + w.year) }
        }.foregroundStyle(soft).font(.system(size: 13))
      }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
    }.contentShape(Rectangle()).onTapGesture {
      if tv.selecting { tv.toggle(w) } else { lib.openTile(w, list) }
    }.onHover { hover = $0 }
      .contextMenu {
        if tv.editing {
          Button(tv.contains(w) ? "Remove from AirPlay queue" : "Add to AirPlay queue") {
            tv.toggle(w)
            lib.message("\(tv.queue.count) in AirPlay queue")
          }
        }
        if !tv.selecting { Button("View work") { lib.open(w, list) } }
        Button(lib.archive.bookmarks?.contains(w.workID) == true ? "Remove bookmark" : "Bookmark without downloading") { lib.toggleBookmark(w) }
        Button(lib.has(w) ? "Remove from collection" : "Save to collection") { lib.collect(w) }
        if lib.has(w) { Button("Organize in groups…") { lib.grouping = w } }
        if w.artist != Building.uncredited { Button("Explore \(w.artist)") { lib.byArtist(w.artist) } }
        if let photo = w.imageCredit {
          Text(photo.credit)
          Link(photo.license, destination: photo.terms)
        }
        if let source = w.source { Link("Open source", destination: source) }
      }
  }
}
private struct ConversationAccess: View {
  @EnvironmentObject var guide: Guide
  @EnvironmentObject var lib: Library

  var body: some View {
    VStack(spacing: 14) {
      Text("Choose your ChatGPT account to see its conversations on this Mac.")
        .foregroundStyle(soft)
      if guide.needsRestore {
        Button("Show conversations") { guide.showAccount() }
          .disabled(guide.busy || guide.answering)
      } else {
        Button("Connect ChatGPT") { lib.settings = true }
      }
      if !guide.status.isEmpty { Text(guide.status).foregroundStyle(gold) }
    }.frame(maxWidth: .infinity).padding(.top, 100)
  }
}

struct GalleryView: View {
  let conversationOwner: String?
  @EnvironmentObject var tv: TVSession
  @EnvironmentObject var lib: Library
  @AppStorage("small") var compact = false
  @State private var retries = PassthroughSubject<Void, Never>()
  @State private var width: CGFloat = 1240
  @FocusState var searching: Bool
  @State var timeline = false
  @State private var showingSearch = false
  @State private var displayed: (search: GallerySearch, results: GalleryResults)?
  var sections: [String] {
    tv.selecting || lib.choosing
      ? ["Explore", "Collection"]
      : ["For You", "Explore", "Tours", "Collection"]
  }
  var searchField: some View {
    HStack(spacing: 9) {
      Image(systemName: "magnifyingglass")
      let prompt = lib.scope == .world ? "Place, work or creator"
        : lib.scope == .movements ? "Movement or creator" : "Search works or creators"
      TextField(width < 1150 ? "Search" : prompt, text: $lib.query).focused($searching)
      .textFieldStyle(.plain).foregroundStyle(paper)
      .onSubmit { lib.rememberQuery() }
      .onChange(of: searching) { _, focus in
        if !focus {
          lib.rememberQuery()
          showingSearch = false
        }
      }
      Button {
        lib.query = ""
        searching = false
        showingSearch = false
      } label: {
        Image(systemName: "xmark.circle.fill")
      }.buttonStyle(.plain).help("Close search")
    }.foregroundStyle(soft).frame(width: width < 1150 ? 138 : 198, height: 34)
      .overlay(alignment: .bottom) { Rectangle().fill(paper.opacity(0.24)).frame(height: 1) }
      .onAppear { if showingSearch { searching = true } }
  }
  @ViewBuilder var top: some View {
    let compactBar = width < 1150
    HStack(spacing: 0) {
      HStack(spacing: 9) {
        VesperMark().fill(gold).frame(width: 25, height: 22)
          .accessibilityLabel("Vesper").accessibilityHidden(!compactBar)
        if !compactBar { Text("Vesper").font(serif(23)).tracking(-0.5) }
        DisciplineMenu()
      }.padding(.leading, compactBar ? 86 : 102).frame(maxWidth: .infinity, alignment: .leading)
      HStack(spacing: compactBar ? 30 : min(54, width * 0.032)) {
        ForEach(sections, id: \.self) { s in
          Button {
            searching = false
            showingSearch = false
            lib.switchSection(s)
          } label: {
            Text(s).font(.system(size: compactBar ? 13 : 14, weight: lib.section == s ? .semibold : .regular)).lineLimit(1)
              .foregroundStyle(lib.section == s ? paper : soft)
              .frame(height: 40).contentShape(Rectangle())
              .overlay(alignment: .bottom) {
                if lib.section == s { Rectangle().fill(gold).frame(width: 22, height: 2) }
              }
          }.buttonStyle(.plain)
        }
      }.fixedSize()
      HStack(spacing: compactBar ? 8 : 14) {
        if showingSearch || !lib.query.isEmpty {
          searchField
        } else {
          Tool("magnifyingglass", "Search (⌘K)") {
            if !["Explore", "Collection"].contains(lib.section)
              || lib.shelf == "Searches"
            {
              lib.switchSection("Explore")
            }
            showingSearch = true
          }
        }
        if tv.movie != nil || tv.progress != nil || !tv.queue.isEmpty || tv.selecting {
          Tool("airplayvideo", tv.selecting ? "Finish selection" : "AirPlay slideshow (⇧⌘P)", true)
          { tv.open(lib, conversationOwner: conversationOwner) }
        }
        Menu {
          Button {
            lib.draft = lib.taste
            lib.editingTaste = true
          } label: {
            Label("My taste…", systemImage: "person.crop.circle")
          }.disabled(tv.selecting || lib.choosing)
          if !tv.selecting {
            Divider()
            Button {
              tv.open(lib, conversationOwner: conversationOwner)
            } label: {
              Label("AirPlay slideshow…", systemImage: "airplayvideo")
            }
          }
          Divider()
          Button {
            lib.settings = true
          } label: {
            Label("Settings…", systemImage: "gearshape")
          }
          Button {
            lib.about = true
          } label: {
            Label("About Vesper", systemImage: "info.circle")
          }
        } label: {
          Image(systemName: "ellipsis").font(.system(size: 17)).foregroundStyle(paper)
            .frame(width: 34, height: 34).contentShape(Rectangle())
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).controlSize(.large).fixedSize()
          .accessibilityLabel("Vesper options").help("My taste, AirPlay, settings and about")
      }.padding(.trailing, 30).frame(maxWidth: .infinity, alignment: .trailing)
    }
    .frame(height: compactBar ? 56 : 64)
  }
  var controls: some View {
    HStack(spacing: 9) {
      if lib.section == "Explore" {
        Pill(label: "Map", icon: "map") { lib.showWorldMap() }.help("Browse the world map")
      }
      if lib.scope != .artists && lib.scope != .movements {
        Tool("clock", "Sort chronologically", timeline) { timeline.toggle() }
      }
      Tool(compact ? "square.grid.2x2" : "square.grid.3x3", "Change thumbnail size") {
        compact.toggle()
      }
    }
  }
  func stacks(_ works: [Work], skipping: Int) -> [[Work]] {
    let n = max(2, Int((width - 48) / (compact ? 188 : 267)))
    var columns = Array(repeating: [Work](), count: n)
    var height = Array(repeating: 0.0, count: n)
    for w in works.prefix(lib.filterLimit).dropFirst(skipping) {
      let i = height.indices.min { height[$0] < height[$1] }!
      columns[i].append(w)
      height[i] += 1 / w.proportion + 0.32
    }
    return columns
  }
  var heading: String {
    if lib.section == "Collection" { return lib.shelf == "Saved" ? "Your collection" : lib.shelf }
    if lib.scope == .all {
      if !lib.query.isEmpty { return "Search results" }
      if lib.discipline == .architecture { return "Buildings" }
      if lib.discipline == .painting { return "Paintings" }
    }
    return lib.scope.title
  }
  func subtitle(_ works: [Work], artists: Int, profiles: Int, hasRecords: Bool) -> String {
    if works.isEmpty, profiles > 0 {
      return profiles == 1 ? "1 artist profile" : "\(profiles) artist profiles"
    }
    if lib.scope == .artists { return artists == 1 ? "1 creator" : "\(artists.formatted()) creators" }
    if lib.section == "Collection" && lib.shelf == "Searches" {
      return "Repeat a search in Explore"
    }
    var count = works.count == 1 ? "1 work" : "\(works.count.formatted()) works"
    if case .route(let id, _) = lib.scope, let route = lib.archive.routes?.first(where: { $0.id == id }) {
      return route.subject.detail + "  ·  " + count
    }
    if let page = lib.artistGallery {
      if works.isEmpty, lib.query.isEmpty {
        return page.loading ? "Searching collections…" : (hasRecords ? "Museum records" : "No works loaded")
      }
      if works.isEmpty, hasRecords { return "Museum records" }
      if page.loading { count += "  ·  Searching collections…" }
      else if page.more { count += "  ·  More available" }
    }
    if lib.scope == .movement("Bauhaus") { return count + "  ·  Includes works by Bauhaus artists" }
    if lib.section == "Collection" && ["Saved", "Groups"].contains(lib.shelf) {
      return count + "  ·  Available offline"
    }
    return count
  }
  var body: some View {
    let search = GallerySearch(lib, conversationOwner: conversationOwner, timeline: timeline)
    let group = search.scope == .artists
    // Keep the grid stable while typing, but never reuse a different shelf or scope.
    let results = displayed.flatMap { previous in
      previous.search.scope == search.scope && previous.search.discipline == search.discipline
        && previous.search.sources == search.sources && previous.search.source == search.source ? previous.results : nil
    }
    let list = results?.works ?? []
    let artists = results?.creators ?? []
    let cards = results?.movements ?? []
    let browser = search.scope == .movements
    let movement = search.scope.movementName
    let showIntro = movement != nil && !list.isEmpty && search.query.isEmpty && !tv.selecting && !lib.choosing
    let highlights = showIntro && !timeline && list.count - search.online.count >= MovementCatalog.highlightThreshold ? 5 : 0
    let profiles = lib.artistProfiles(matching: search.query).filter { profile in
      !(results?.links.contains(profile.label) ?? false)
        && !(results?.creatorNames.contains(profile.label) ?? false)
    }
    let records = lib.artistGallery?.records(matching: search.query) ?? []
    let cols = [GridItem(.adaptive(minimum: compact ? 168 : 236), spacing: 20, alignment: .top)]
    VStack(spacing: 0) {
      top
      if lib.section == "For You" && !tv.selecting {
        ForYou()
      } else if lib.section == "Tours" && !tv.selecting {
        ToursView()
      } else {
        if tv.selecting { SelectionBar(list: Array(list.prefix(lib.filterLimit))) }
        if lib.choosing {
          HStack {
            Text("Choose a second work to compare with " + (lib.active?.title ?? "")).lineLimit(
              1)
            Spacer()
            Button("Cancel") { lib.choosing = false }
          }.padding().background(dim)
        }
        if lib.scope == .world {
          WorldMap(stops: results?.stops, focus: lib.mapFocus)
        } else {
          ScrollViewReader { proxy in
            ScrollView {
              VStack(alignment: .leading, spacing: 16) {
                Color.clear.frame(height: 0).id("start")
                HStack(spacing: 18) {
                  if lib.scope.isArtist {
                    Tool("arrow.left", lib.artistBackLabel) { lib.backToArtists() }
                  } else if movement != nil {
                    Tool("arrow.left", "Back to styles & movements") { lib.backToMovements() }
                  }
                  VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 18) {
                      Text(heading).font(serif(30)).lineLimit(1)
                      if lib.section == "Explore" { CatalogMenu() }
                    }
                    Text(browser ? (cards.count == 1 ? "1 gallery" : "\(cards.count) galleries") : subtitle(list, artists: artists.count, profiles: profiles.count, hasRecords: !records.isEmpty))
                      .foregroundStyle(soft).lineLimit(1)
                  }
                  if lib.section == "Collection" && !lib.choosing && !tv.selecting {
                    Shelves()
                  }
                  Spacer()
                  if lib.section == "Explore" && (group || lib.scope == .all), ArtistDiscovery.eligible(lib.query) {
                    if lib.discipline != .architecture { ArtistSearch(query: lib.query).id(lib.query) }
                    if lib.discipline != .painting { SiteSearch(query: lib.query).id(lib.query) }
                  }
                  if case .route(let id, _) = lib.scope { SiteTourButton(id: id) }
                  if let page = lib.artistGallery {
                    if page.loading {
                      ProgressView().controlSize(.small)
                    } else if !page.failed.isEmpty {
                      Pill(label: "Retry search", icon: "arrow.clockwise") { lib.findWorks(retry: true) }
                        .help("Couldn’t reach " + page.failed.map(\.name).sorted().joined(separator: " and "))
                    }
                  }
                  if lib.section == "Collection" && lib.shelf == "Saved" {
                    Pill(label: "Show in Finder", icon: "folder") {
                      NSWorkspace.shared.open(gallery)
                    }
                  }
                  if lib.shelf != "Searches" { controls.fixedSize() }
                }
                if !profiles.isEmpty || results?.links.isEmpty == false {
                  ArtistProfiles(local: results?.links ?? [], matches: profiles)
                }
                if lib.scope.isArtist {
                  ArtistProfile(works: lib.artistGallery?.works ?? list, page: lib.artistGallery)
                }
                if let movement, showIntro {
                  MovementIntro(name: movement, artists: results?.movementArtists ?? [], works: list,
                    highlights: highlights, retries: retries)
                }
                if browser && !cards.isEmpty {
                  MovementIndex(cards: cards, columns: cols, searching: !search.query.isEmpty, retries: retries)
                } else if lib.section == "Collection" && lib.shelf == "Searches" {
                  SearchArchive()
                } else if lib.section == "Collection" && lib.shelf == "Conversations" && conversationOwner == nil {
                  ConversationAccess()
                } else if list.isEmpty && displayed?.search != search {
                  ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                } else if list.isEmpty && profiles.isEmpty && records.isEmpty
                  && !(lib.artistGallery != nil && lib.query.isEmpty)
                {
                  VStack(spacing: 14) {
                    Image(systemName: lib.section == "Collection" ? "heart" : "magnifyingglass").font(
                      .system(size: 32)
                    ).foregroundStyle(gold)
                    Text(
                      lib.section == "Collection" && lib.query.isEmpty
                        ? (lib.shelf == "Saved" ? "Keep a work close" : "Nothing here yet")
                        : browser ? "No matching styles or movements" : "No matching works"
                    ).font(serif(28))
                    Text(
                      lib.section == "Collection" && lib.query.isEmpty
                        ? lib.emptyShelf
                        : lib.section == "Explore" && (group || lib.scope == .all)
                          && lib.discipline != .architecture && ArtistDiscovery.eligible(lib.query)
                          ? "Choose Find artists online to look beyond the local catalog."
                          : "Try another spelling or search all \(lib.all.count) records."
                    ).foregroundStyle(soft)
                    if lib.query.folding(
                      options: [.diacriticInsensitive, .caseInsensitive], locale: .current
                    ).contains("dali") {
                      Link(
                        "Explore the official Salvador Dalí catalogue ↗",
                        destination: URL(
                          string:
                            "https://catalogues.salvador-dali.org/catalogues/en/catalogue-raisonne-paintings/"
                        )!)
                    }
                    Pill(label: browser ? "Show all movements" : "Explore works", icon: "arrow.right") {
                      if browser { lib.query = "" } else { lib.switchSection("Explore") }
                    }
                  }.frame(maxWidth: .infinity).padding(.top, 100)
                } else if group && !list.isEmpty {
                  LazyVGrid(columns: cols, spacing: 28) {
                    ForEach(artists.prefix(lib.filterLimit)) { w in
                      let name = w.artist
                      Button {
                        lib.browse(.artist(name))
                      } label: {
                        VStack(alignment: .leading, spacing: 9) {
                          Artwork(w: w, focal: 0.22, retries: retries).aspectRatio(
                            1.42, contentMode: .fit
                          ).clipShape(
                            RoundedRectangle(cornerRadius: 10))
                          Text(name).font(serif(21)).lineLimit(1)
                          Text(w.bio).font(.system(size: 12)).foregroundStyle(soft).lineLimit(1)
                        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                      }.buttonStyle(.plain)
                    }
                  }
                } else if !list.isEmpty {
                  let columns = stacks(list, skipping: highlights)
                  HStack(alignment: .top, spacing: 20) {
                    ForEach(columns.indices, id: \.self) { i in
                      LazyVStack(spacing: 22) {
                        ForEach(columns[i]) { w in Tile(w: w, list: list, retries: retries) }
                      }.frame(maxWidth: .infinity)
                    }
                  }
                }
                if (group ? artists.count : list.count) > lib.filterLimit {
                  Pill(label: "Show more", icon: "plus") { lib.filterLimit += 40 }.frame(
                    maxWidth: .infinity)
                } else if let page = lib.artistGallery, page.more || (page.loading && !list.isEmpty) {
                  if page.loading {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                  } else {
                    Pill(label: "Find more works", icon: "plus") {
                      lib.filterLimit += ArtistDiscovery.pageSize
                      lib.findWorks()
                    }.frame(maxWidth: .infinity)
                  }
                }
                if showIntro, let movement, lib.discipline != .architecture,
                  ArtistDiscovery.movementArticles[movement] != nil, list.count <= lib.filterLimit
                {
                  MovementLookup()
                }
                if !records.isEmpty { MetRecordLinks(records: records) }
                if showIntro, let examples = results?.comparisons, !examples.isEmpty {
                  Kicker("Visual connections across styles").padding(.top, 14)
                  MovementStrip(works: examples, retries: retries)
                }
                if showIntro && !cards.isEmpty {
                  Kicker("Related movements").padding(.top, 14)
                  LazyVGrid(columns: cols, spacing: 22) {
                    ForEach(cards) { card in MovementCard(card: card, retries: retries) }
                  }
                }
              }.padding(.horizontal, 34).padding(.bottom, 40)
            }.scrollIndicators(.never).onChange(
              of: [lib.section, displayed?.search.query ?? "", lib.shelf, lib.discipline.rawValue]
            ) {
              _, _ in proxy.scrollTo("start", anchor: .top)
            }.onChange(of: lib.scope) { _, _ in proxy.scrollTo("start", anchor: .top) }
          }
        }
      }
    }.background(ink).background(
      GeometryReader { g in
        Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { _, x in width = x
        }
      }
    ).task(id: search) {
      guard lib.section == "Explore" || lib.section == "Collection" else { return }
      do {
        if !search.query.isEmpty { try await Task.sleep(for: .milliseconds(65)) }
        let next = try await search.results()
        guard !Task.isCancelled, search.query == lib.query else { return }
        displayed = (search, next)
      } catch is CancellationError {}
      catch { lib.problem = error.localizedDescription }
    }.task(id: lib.query) {
      guard !lib.query.isEmpty, searching else { return }
      do {
        try await Task.sleep(for: .seconds(1))
        lib.rememberQuery()
      } catch {}
    }.onChange(of: lib.query) { _, _ in
      if lib.filterLimit != 40 { lib.filterLimit = 40 }
    }.onChange(of: lib.shelf) { _, shelf in
      if shelf == "Searches" { showingSearch = false }
    }.onChange(of: lib.focusSearch) { _, _ in
      showingSearch = true
      searching = true
    }.onChange(of: lib.section) { _, section in
      if !["Explore", "Collection"].contains(section) { showingSearch = false }
    }
  }
}
