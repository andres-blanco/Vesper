import Combine
import SwiftUI

struct MovementIndex: View {
  let cards: [MovementSummary]
  let columns: [GridItem]
  let searching: Bool
  let retries: PassthroughSubject<Void, Never>

  var body: some View {
    let full = cards.filter { $0.count >= MovementCatalog.highlightThreshold }
    if searching || full.isEmpty {
      grid(cards)
    } else {
      let featured = MovementCatalog.featured.compactMap { name in full.first { $0.name == name } }
      let others = full.filter { !MovementCatalog.featured.contains($0.name) }
      if !featured.isEmpty { grid(featured) }
      if !others.isEmpty {
        if !featured.isEmpty { Kicker("More galleries").padding(.top, 14) }
        grid(others)
      }
      if cards.count > full.count {
        Kicker("Smaller galleries").padding(.top, 14)
        grid(cards.filter { $0.count < MovementCatalog.highlightThreshold })
      }
    }
  }

  private func grid(_ galleries: [MovementSummary]) -> some View {
    LazyVGrid(columns: columns, spacing: 28) {
      ForEach(galleries) { card in MovementCard(card: card, retries: retries) }
    }
  }
}

struct MovementCard: View {
  @EnvironmentObject var lib: Library
  let card: MovementSummary
  let retries: PassthroughSubject<Void, Never>
  @State private var hover = false

  var body: some View {
    Button {
      lib.browse(.movement(card.name))
    } label: {
      VStack(alignment: .leading, spacing: 9) {
        Artwork(w: card.cover, focal: 0.34, retries: retries)
          .aspectRatio(1.55, contentMode: .fit)
          .clipShape(RoundedRectangle(cornerRadius: 10))
          .overlay {
            RoundedRectangle(cornerRadius: 10).strokeBorder(hover ? gold : dim)
          }
        HStack(alignment: .firstTextBaseline) {
          Text(card.name).font(serif(20)).foregroundStyle(hover ? gold : paper)
            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 5)
          Text(card.count.formatted()).foregroundStyle(soft).monospacedDigit()
        }
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hover = $0 }
      .accessibilityLabel(card.name + (card.count == 1 ? ", 1 work" : ", \(card.count) works"))
  }
}

struct MovementIntro: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  let name: String
  let artists: [String]
  let works: [Work]
  let highlights: Int
  let retries: PassthroughSubject<Void, Never>

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top, spacing: 30) {
        if let intro = styles[name] ?? works.first?.text {
          Text(intro).lineSpacing(4).foregroundStyle(soft).frame(maxWidth: 720, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        Pill(label: "Plan a tour", icon: "map") {
          guide.coursePrompt = name
          lib.switchSection("Tours")
        }.disabled(guide.planning)
      }
      if !artists.isEmpty {
        ScrollView(.horizontal) {
          HStack(spacing: 9) {
            ForEach(artists, id: \.self) { artist in
              Button { lib.byArtist(artist) } label: {
                HStack(spacing: 7) {
                  Text(artist).lineLimit(1)
                  Image(systemName: "arrow.up.right").font(.caption)
                }.foregroundStyle(gold).padding(.horizontal, 12).padding(.vertical, 8)
                  .background(surface, in: Capsule())
              }.buttonStyle(.plain).help("Explore " + artist)
            }
          }
        }.scrollIndicators(.never)
      }
      if highlights > 0 {
        Kicker("Start here").padding(.top, 6)
        MovementStrip(works: works, highlights: highlights, retries: retries)
        Kicker("Explore the collection").padding(.top, 8)
      }
    }
  }
}

struct MovementLookup: View {
  @EnvironmentObject var lib: Library
  var body: some View {
    let page = lib.movementPage
    HStack(spacing: 12) {
      if page.loading {
        ProgressView().controlSize(.small)
        Text("Looking for open images…")
      } else {
        if page.failed {
          Text("Couldn’t reach Wikimedia.")
        } else if page.emptyPage {
          Text("No new open images in this batch.")
        } else if !page.works.isEmpty {
          Text("Added \(page.works.count) from Wikimedia")
        }
        if page.offset != nil {
          Pill(label: page.failed ? "Retry search" : "Find more works online", icon: "globe") {
            lib.findMovementWorks()
          }.foregroundStyle(gold).help("Look for works classified in this movement on Wikidata")
        }
      }
    }.foregroundStyle(soft).frame(maxWidth: .infinity)
  }
}

struct MovementStrip: View {
  @EnvironmentObject var lib: Library
  let works: [Work]
  var highlights = 0
  let retries: PassthroughSubject<Void, Never>
  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      ForEach(works.prefix(highlights > 0 ? highlights : 5)) { work in
        Button { lib.open(work, works) } label: {
          VStack(alignment: .leading, spacing: 6) {
            Artwork(w: work, focal: 0.35, retries: retries)
              .aspectRatio(highlights > 0 ? 1.12 : 1.36, contentMode: .fit)
              .clipShape(RoundedRectangle(cornerRadius: 8))
            Text(work.title).font(serif(17)).lineLimit(1)
            Text(highlights > 0 ? work.artist : work.movement).foregroundStyle(soft).lineLimit(1)
          }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).help(work.title)
      }
      ForEach(0..<max(0, 5 - works.count), id: \.self) { _ in
        Color.clear.frame(maxWidth: .infinity).frame(height: 1)
      }
    }
  }
}
