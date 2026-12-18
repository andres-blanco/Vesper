import SwiftUI

struct SiteSearch: View {
  @EnvironmentObject var lib: Library
  let query: String
  @State private var showing = false
  @State private var matches = [SiteSubject]()
  @State private var selection: SiteSubject?
  @State private var error = ""
  @State private var attempt = 0
  @State private var loading = true

  var body: some View {
    Pill(label: "Architects & places", icon: "globe") { showing = true }
      .help("Search Wikidata for an architect, neighborhood or landmark")
      .popover(isPresented: $showing) {
        VStack(alignment: .leading, spacing: 14) {
          Kicker("Architects & places on Wikidata")
          if loading {
            HStack {
              ProgressView().controlSize(.small)
              Text(selection.map { "Finding views for " + $0.name + "…" } ?? "Searching…")
            }
          } else if !error.isEmpty {
            Text(error).fixedSize(horizontal: false, vertical: true)
            Button("Try again") { attempt += 1 }
            if selection != nil { Button("Other matches") { selection = nil } }
          } else if matches.isEmpty {
            Text("No architect or place found. Try a full name or a different spelling.")
          } else {
            ScrollView {
              VStack(spacing: 0) {
                ForEach(matches) { match in
                  Button {
                    selection = match
                  } label: {
                    VStack(alignment: .leading, spacing: 4) {
                      Text(match.name).font(serif(19))
                      Text(match.detail).font(.caption).foregroundStyle(soft).lineLimit(2)
                    }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 64)
                      .contentShape(Rectangle())
                  }.buttonStyle(.plain)
                }
              }
            }.frame(height: min(380, CGFloat(matches.count) * 64))
          }
        }.padding(20).frame(width: 360, alignment: .leading)
          .task(id: "\(attempt)-\(selection?.id ?? "")") {
            loading = true
            error = ""
            do {
              if let selection {
                _ = try await lib.discoverSites(selection)
                try Task.checkCancellation()
                showing = false
                lib.showSites(selection)
              } else {
                matches = try await lib.artistDiscovery.siteSubjects(query)
              }
            } catch {
              if Task.isCancelled { return }
              self.error =
                (error as? Problem)?.localizedDescription
                ?? "The online lookup failed. Check your connection and retry."
            }
            loading = false
          }
      }.onChange(of: showing) { _, on in if !on { selection = nil } }
  }
}

struct SiteTourButton: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  let id: String
  var body: some View {
    if let route = lib.archive.routes?.first(where: { $0.id == id }) {
      Pill(label: "Plan a tour", icon: "map", primary: true) {
        guide.coursePrompt = route.name
        guide.selectedSiteRoute = id
        lib.switchSection("Tours")
      }.disabled(guide.planning)
    }
  }
}
