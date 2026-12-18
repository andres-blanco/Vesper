import SwiftUI

struct AboutVesper: View {
  @Environment(\.dismiss) private var dismiss

  @State private var credits = false

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack(spacing: 14) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 3) {
          Text("Vesper").font(serif(31))
          if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            Text("Version \(version)").foregroundStyle(soft)
          }
        }
      }
      Divider()
      VStack(alignment: .leading, spacing: 9) {
        Kicker("Image sources")
        Text(
          "Artist galleries look up works through Wikidata, The Met and Cleveland. Architects and places use Wikidata records and Wikimedia Commons photos. Previews load as you browse."
        )
        .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
      }
      VStack(spacing: 12) {
        source(
          "The Metropolitan Museum of Art", "images.metmuseum.org",
          "https://www.metmuseum.org/art/collection")
        source(
          "Cleveland Museum of Art", "openaccess-cdn.clevelandart.org",
          "https://www.clevelandart.org/art/collection/search")
        source("National Gallery of Art, Washington", "api.nga.gov", "https://www.nga.gov/artworks")
        source(
          "Smithsonian’s National Museum of Asian Art", "ids.si.edu",
          "https://asia.si.edu/explore-art-culture/collections/search/")
        source("Smithsonian American Art Museum", "ids.si.edu", "https://americanart.si.edu/art")
        source("Wikimedia Commons", "thumb.wikimedia.org, upload.wikimedia.org", "https://commons.wikimedia.org/")
      }
      Text(
        "Press Space on a work for its source. Each building view lists its own photographer or illustrator and license. Gallery thumbnails may be cropped to fit."
      )
      .foregroundStyle(soft).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
      Divider()
      HStack {
        Button("Artwork credits…") { credits = true }
          .sheet(isPresented: $credits) { ArtworkCredits(works: ArtworkCredits.curated) }
        Button("Show collection folder") { NSWorkspace.shared.open(gallery) }
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
      }
    }
    .padding(28).frame(width: 540).foregroundStyle(paper).background(surface)
    .preferredColorScheme(.dark)
  }

  private func source(_ name: String, _ host: String, _ page: String) -> some View {
    Link(destination: URL(string: page)!) {
      HStack(spacing: 8) {
        Text(name).foregroundStyle(gold)
        Spacer()
        Text(host).font(.caption).foregroundStyle(soft)
        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(gold)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).help("Visit \(name)")
  }
}

struct ArtworkCredits: View {
  @Environment(\.dismiss) private var dismiss
  @State private var search = ""
  let works: [Work]

  static var curated: [Work] {
    Catalog.feature + Architecture.buildings.flatMap(\.works) + PlaceCollection.data.pictures.map(\.work)
  }

  private var matches: [Work] {
    if search.isEmpty { return works }
    return works.filter {
      [$0.title, $0.artist, $0.museum, $0.imageCredit?.credit ?? $0.imported?.credit?.name ?? "", $0.imageCredit?.label ?? ""]
        .joined(separator: " ").localizedCaseInsensitiveContains(search)
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Artwork credits").font(serif(26))
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
      }
      Text("Previews may be cropped. Follow the source links for rights and reuse details. Photo licenses cover the photograph.").font(.callout).foregroundStyle(soft)
      TextField("Search by work, artist, photographer or museum", text: $search)
        .textFieldStyle(.roundedBorder)
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 10) {
          if matches.isEmpty { Text("No matching credits").foregroundStyle(soft) }
          ForEach(Array(matches.enumerated()), id: \.offset) { _, work in
            Divider()
            VStack(alignment: .leading, spacing: 5) {
              Text(work.title).font(.headline)
              Text([work.artist, work.year, work.museum].filter { !$0.isEmpty }.joined(separator: " · "))
              if let photo = work.imageCredit {
                PhotoCredit(photo: photo)
              } else if let credit = work.imported?.credit {
                SourceCredit(credit: credit, source: work.source)
              } else {
                if work.id == "jupiter" { Text("© Photo RMN – René-Gabriel Ojéda") }
                if work.id == "cubism" { Text("© foto Stedelijk Museum Amsterdam") }
                HStack {
                  if let url = work.source { Link("Source ↗", destination: url) }
                  if work.featured {
                    switch work.originalURL?.host {
                    case "images.metmuseum.org", "openaccess-cdn.clevelandart.org":
                      Link("CC0 ↗", destination: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!)
                    case "api.nga.gov":
                      Link("NGA Open Access ↗", destination: URL(string: "https://www.nga.gov/artworks/free-images-and-open-access")!)
                    default: Text("Marked public domain on Wikimedia Commons")
                    }
                  }
                }.font(.caption)
              }
            }.fixedSize(horizontal: false, vertical: true)
          }
        }.textSelection(.enabled)
      }
    }.padding(24).frame(width: 570, height: 550).foregroundStyle(paper).background(surface)
      .tint(gold).preferredColorScheme(.dark)
  }
}
