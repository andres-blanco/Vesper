import SwiftUI

struct ArtistName: View {
  @EnvironmentObject private var lib: Library
  let name: String
  var color: Color = soft
  @State private var hovered = false

  var body: some View {
    if name.isEmpty || name == Building.uncredited {
      Text(name).foregroundStyle(color)
    } else {
      Button {
        lib.byArtist(name)
      } label: {
        Text(name).underline(hovered).foregroundStyle(hovered ? gold : color)
      }
      .buttonStyle(.plain)
      .onHover { hovered = $0 }
      .help("Explore works by " + name)
      .accessibilityHint("Open creator profile")
    }
  }
}

// Free-form searches stay local until the reader explicitly asks for an artist lookup.
struct ArtistSearch: View {
  @EnvironmentObject var lib: Library
  let query: String
  @State private var showing = false
  @State private var matches: [ArtistMatch]?
  @State private var failed = false
  @State private var attempt = 0

  var body: some View {
    Pill(label: "Find artists online", icon: "globe") { showing = true }
      .help("Look up this name on Wikidata")
      .popover(isPresented: $showing) {
        VStack(alignment: .leading, spacing: 14) {
          Kicker("Artists on Wikidata")
          if failed {
            Text("Couldn’t reach Wikidata.")
            Button("Try again") { attempt += 1 }
          } else if let matches {
            if matches.isEmpty {
              Text("No artist found. Try a full name or another spelling.").foregroundStyle(soft)
            } else {
              ScrollView {
                VStack(spacing: 0) {
                  ForEach(matches) { match in
                    Button {
                      showing = false
                      lib.browse(.artist(match.label), match: match)
                    } label: {
                      VStack(alignment: .leading, spacing: 4) {
                        Text(match.label).font(serif(19))
                        Text(match.description ?? "").font(.caption).foregroundStyle(soft)
                          .lineLimit(1)
                      }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 60)
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                  }
                }
              }.frame(height: min(360, CGFloat(matches.count) * 60))
            }
          } else {
            ProgressView().controlSize(.small)
          }
        }.padding(20).frame(width: 350, alignment: .leading)
          .task(id: attempt) {
            matches = nil
            failed = false
            do { matches = try await lib.artistDiscovery.artists(query) } catch {
              if !Task.isCancelled { failed = true }
            }
          }
      }
  }
}

// All creator links lead to the same gallery, including names without a local work.
struct ArtistProfiles: View {
  @EnvironmentObject var lib: Library
  let local: [String]
  let matches: [ArtistMatch]

  var body: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 12) {
        ForEach(local, id: \.self) { name in
          profile(name, bio: lib.sources.index.artistBios[name], match: nil)
        }
        ForEach(matches) { match in
          profile(match.label, bio: match.description, match: match)
        }
      }
    }.scrollIndicators(.never)
  }

  func profile(_ name: String, bio: String?, match: ArtistMatch?) -> some View {
    Button {
      lib.browse(.artist(name), match: match)
    } label: {
      HStack(spacing: 16) {
        VStack(alignment: .leading, spacing: 4) {
          Text(name).font(serif(20)).lineLimit(1)
          if let bio, !bio.isEmpty { Text(bio).font(.caption).foregroundStyle(soft).lineLimit(1) }
        }
        Spacer()
        Image(systemName: "arrow.right").foregroundStyle(gold)
      }.frame(width: 250, height: 45).padding(14)
        .background(surface, in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle())
    }.buttonStyle(.plain).help("Explore works by " + name)
  }
}

struct ArtistProfile: View {
  @EnvironmentObject var lib: Library
  let works: [Work]
  let page: ArtistGallery?

  var body: some View {
    let bio = page?.bio ?? works.first?.bio ?? ""
    let dates = works.compactMap { lib.sources.index.years[$0.id] ?? CatalogIndex.startYear($0.year) }
    let collections = Set(works.map(\.museum).filter { !$0.isEmpty }).sorted()
    VStack(alignment: .leading, spacing: 9) {
      HStack(spacing: 16) {
        Kicker(works.first?.building != nil ? "Architect profile" : "Artist profile")
        if !bio.isEmpty { Text(bio).foregroundStyle(soft).lineLimit(2) }
        Spacer()
        if let id = page?.artistID, ArtistDiscovery.entity(id),
          let url = URL(string: "https://www.wikidata.org/wiki/" + id)
        {
          Link("Wikidata ↗", destination: url)
        }
      }
      HStack(spacing: 14) {
        if let first = dates.min(), let last = dates.max(), first > 0, first != last {
          Text("Works from \(String(first))–\(String(last))")
        }
        if !collections.isEmpty {
          Text(collections.prefix(2).joined(separator: "  ·  ")
            + (collections.count > 2 ? "  +\(collections.count - 2)" : ""))
            .lineLimit(1).help(collections.joined(separator: "\n"))
        }
      }.font(.callout).foregroundStyle(soft)
      if works.isEmpty, let page, !page.loading {
        if !page.failed.isEmpty {
          Text("Some collections couldn’t be reached. Choose Retry search to check again.")
        } else {
          Text("No images available from the collections checked.").foregroundStyle(soft)
        }
      }
    }.padding(.bottom, 4)
  }
}

struct MetRecordLinks: View {
  let records: [ArtistDiscovery.MetRecord]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Kicker("At The Met")
      Text("Open these records in your browser to see what the museum makes available.")
        .foregroundStyle(soft)
      ForEach(records) { record in
        Link(destination: record.url) {
          HStack(spacing: 12) {
            Text(record.title).font(serif(20)).foregroundStyle(paper)
            Spacer()
            Text(record.date).foregroundStyle(soft)
            Image(systemName: "arrow.up.right").foregroundStyle(gold)
          }.padding(16).background(surface, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain)
      }
    }.frame(maxWidth: 580, alignment: .leading).padding(.vertical, 12)
  }
}
