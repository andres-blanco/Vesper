import SwiftUI

struct Pathway: Identifiable {
  let title: String
  let ids: [String]
  let search: String
  var id: String { title }
  init(_ title: String, _ search: String, _ codes: String) {
    self.title = title
    self.search = search
    ids = codes.split(separator: " ").map(String.init)
  }
  static let paths = [
    Pathway(
      "Bauhaus & geometry", "Bauhaus",
      "moholy klee cma-143278 delau black comp7"),
    Pathway(
      "Ink & space", "ink",
      "cma-139454 36005 36457 cma-132015 cma-113945 cma-90249 cma-152435 36105 450588 447046"),
    Pathway("Japan", "Japan", "45434 37358 cma-135180 cma-139454 cma-707624 cma-152435"),
    Pathway(
      "China & Korea", "Korea",
      "cma-159836 36005 cma-169545 cma-113945 36029 36105 cma-90249 36457 cma-132015"),
    Pathway(
      "Persia & the book", "Iran",
      "451023 447804 446540 446265 449000 451403 450588 448281 446288 447046"),
    Pathway(
      "South Asia & Tibet", "India",
      "cma-170835 cma-137890 cma-144961 cma-153374 cma-136335 cma-113026"),
    Pathway("Ethiopia & Egypt", "Ethiopia", "cma-535124 317618 319625 cma-145925 447046"),
    Pathway(
      "The Americas", "Mexico",
      "321291 cma-138881 10481 10497 11080 12127"),
    Pathway(
      "Sacred images", "icon",
      "cma-283088 36029 cma-168322 319625 cma-136335 435728 317618 435671 cma-144961 463604"),
    Pathway(
      "Dreams & symbols", "Symbolism",
      "cyclops 435683 437153 tanguy 437383 klee 437380"),
  ]
}

struct DiscoveryTile: View {
  @EnvironmentObject var lib: Library
  let item: DiscoveryItem
  let list: [Work]
  let height: CGFloat
  let blind: Bool
  @State private var hover = false
  var body: some View {
    let w = item.work
    VStack(alignment: .leading, spacing: 8) {
      Button {
        lib.open(w, list)
      } label: {
        Artwork(w: w, size: 900, focal: w.proportion < 0.8 ? 0.32 : 0.5)
          .frame(height: height).clipShape(RoundedRectangle(cornerRadius: 8))
          .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(hover ? gold : dim))
      }.buttonStyle(.plain).accessibilityLabel(w.title)
        .overlay(alignment: .topTrailing) {
          if hover || lib.has(w) {
            SaveButton(w: w).background(.black.opacity(0.68), in: Circle()).padding(8)
          }
        }
      if !blind {
        Text(w.title).font(.system(size: 15, weight: .medium)).lineLimit(1).help(w.title)
        Text(item.reason).foregroundStyle(soft).lineLimit(2).font(.callout).help(item.reason)
      }
    }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      .onHover { hover = $0 }.contextMenu {
        Button("View work") { lib.open(w, list) }
        Button(lib.has(w) ? "Remove from collection" : "Save to collection") { lib.collect(w) }
        if let a = item.reference {
          Button("Compare with " + a.title) {
            lib.open(w, list)
            lib.pair = a
          }
        }
        if let link = w.source { Link("Open source", destination: link) }
      }
  }
}

struct PersonalSelection: View {
  let day: Work
  let viewport: CGSize
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  @State private var items: [DiscoveryItem] = []
  @State private var chosen: Pathway?
  @State private var blind = false
  @State private var explain = false
  @State private var cursor = 0
  @State private var answer = ""
  @State private var request: Task<Void, Never>?
  @State private var extra = [Work]()
  @State private var serial = 0
  var display: [DiscoveryItem] {
    guard let chosen else { return items }
    return chosen.ids.compactMap { lib.record($0) }.map {
      DiscoveryItem(work: $0, reason: $0.movement, reference: nil)
    }
  }
  func reload(_ fresh: Bool = false) {
    let skip = Set(fresh ? items.map(\.id) : [])
    if fresh { lib.discoverySeed += 1 }
    request?.cancel()
    cursor = 0
    answer = ""
    items = lib.discoveryItems(
      seed: lib.discoverySeed, excluding: skip.union([day.id]))
    if lib.discipline == .all && items.count == 10 {
      let excluded = skip.union(lib.archive.saved.map(\.workID))
      var seen = Set<String>()
      let links = lib.connections.filter {
        !excluded.contains($0.place.id)
          && !excluded.contains($0.building) && seen.insert($0.building).inserted
      }
      if links.count >= 2 {
        for (n, slot) in [5, 7].enumerated() {
          let link = links[(lib.discoverySeed * 2 + n) % links.count]
          items[slot] = DiscoveryItem(work: link.place, reason: link.heading, reference: link.art)
        }
      }
    }
  }
  func select(_ path: Pathway?) {
    request?.cancel()
    chosen = path
    cursor = 0
    answer = ""
  }
  var toolbar: some View {
    HStack(spacing: 16) {
      Text(chosen?.title ?? "Follow your eye").font(serif(28))
      Menu {
        Button {
          select(nil)
        } label: {
          if chosen == nil { Label("For you", systemImage: "checkmark") } else { Text("For you") }
        }
        Divider()
        ForEach(Pathway.paths) { path in
          Button {
            select(path)
          } label: {
            if chosen?.id == path.id {
              Label(path.title, systemImage: "checkmark")
            } else {
              Text(path.title)
            }
          }
        }
        Divider()
        Button(lib.pausedIntroduction ? "Resume introduction" : "Try three fresh rounds") {
          if lib.pausedIntroduction {
            lib.resumeIntroduction()
          } else {
            lib.draft = lib.taste
            lib.draft.picks = []
            lib.editProfile()
          }
        }
      } label: {
        Text("Browse themes")
      }.menuStyle(.borderlessButton).fixedSize()
      Spacer()
      Pill(label: blind ? "Show labels" : "Hide labels", icon: blind ? "eye" : "eye.slash") {
        blind.toggle()
      }
      Divider().frame(height: 16)
      if let chosen {
        Pill(label: "Search " + chosen.search, icon: "magnifyingglass") {
          lib.switchSection("Explore")
          lib.query = chosen.search
        }
      } else {
        Pill(label: "Another ten", icon: "shuffle") { reload(true) }
      }
    }
  }
  var grid: some View {
    let shown = display
    let works = shown.map(\.work)
    let availableHeight = viewport.height - (blind ? 230 : 344)
    let height = max(144, min(viewport.width * 0.21, availableHeight / 2))
    return LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: 5),
      spacing: 18
    ) {
      ForEach(shown) { item in
        DiscoveryTile(item: item, list: works, height: height, blind: blind)
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      toolbar.padding(.bottom, 7)
      grid
      if !blind {
        if chosen == nil { connections }
        if !extra.isEmpty {
          Suggestions(
            title: chosen == nil ? "From the wider catalog" : "More from the catalog",
            works: extra, anchor: nil)
          Button("Show other works") { serial += 1 }.buttonStyle(.plain).foregroundStyle(
            gold)
        }
        Divider()
        Kicker("Beyond the catalog   ·   National Gallery of Australia")
        Link(
          "Emily Kam Kngwarray   ↗",
          destination: URL(string: "https://nga.gov.au/exhibitions/emily-kam-kngwarray/")!
        ).font(serif(25))
        Text("Explore the Anmatyerr artist’s paintings and audio tour on the museum’s website.")
          .foregroundStyle(soft)
      }
    }.padding(.top, 16).onAppear {
      if items.isEmpty { reload() }
    }
    .onChange(of: day.id) { _, _ in reload() }
    .onChange(of: lib.taste) { _, _ in reload() }
    .onChange(of: lib.discipline) { _, _ in reload() }
    .onChange(of: guide.hasSignIn) { _, signedIn in
      if !signedIn {
        request?.cancel()
        answer = ""
        explain = false
      }
    }
    .task(
      id: [chosen?.id ?? "", String(lib.discoverySeed), String(serial), day.id] + lib.taste.picks
    ) {
      await updateExtra()
    }
    .onDisappear { request?.cancel() }
  }
  private func updateExtra() async {
    extra = []
    let path = chosen
    let anchors =
      lib.taste.picks.compactMap(lib.record)
      + Array(lib.archive.saved.prefix(6))
    let works = lib.all.dropFirst(lib.feature.count + Architecture.covers.count)
    let matches = await Task.detached(priority: .utility) {
      widerSelection(works, chosen: path, anchors: anchors)
    }.value
    if !Task.isCancelled { extra = matches }
  }
  @ViewBuilder var connections: some View {
    let related = items.dropFirst(5).prefix(3).filter { $0.reference != nil }
    if !related.isEmpty {
      let item = related[related.index(related.startIndex, offsetBy: cursor % related.count)]
      if let a = item.reference {
        let b = item.work
        VStack(alignment: .leading, spacing: 20) {
          HStack {
            Kicker("A connection to try")
            Spacer()
            Button("Another pair") {
              cursor += 1
              answer = ""
            }.buttonStyle(.plain).foregroundStyle(soft).disabled(guide.busy)
          }
          HStack(spacing: 20) {
            HStack(spacing: 3) {
              Artwork(w: a)
              Artwork(w: b)
            }.frame(width: 206, height: 112).clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 8) {
              Text(a.title + "   ×   " + b.title).font(serif(23)).lineLimit(2)
              Text(item.reason).foregroundStyle(soft)
            }
            Spacer()
            Pill(label: "Compare", icon: "rectangle.split.2x1") {
              lib.open(a, [a, b])
              lib.pair = b
            }
            Pill(label: "Ask why", icon: "sparkles") {
              if guide.hasSignIn { explain = true } else { lib.settings = true }
            }.disabled(guide.busy || guide.answering)
          }
          if !answer.isEmpty { Text(answer).lineSpacing(5).textSelection(.enabled) }
        }.alert("Ask the guide about this pair?", isPresented: $explain) {
          Button("Cancel", role: .cancel) {}
          Button("Ask the guide") {
            answer = "Looking at the two works…"
            request = Task {
              do {
                let response = try await guide.connectWorks(a, b)
                if !Task.isCancelled { answer = response }
              } catch { if !Task.isCancelled { answer = error.localizedDescription } }
            }
          }
        } message: {
          Text(
            "Sends the two public previews and artwork records to OpenAI using your ChatGPT plan. Your profile, notes and history stay on this Mac."
          )
        }
      }
    }
  }
}
