import SwiftUI

struct DisciplineMenu: View {
  @EnvironmentObject var lib: Library
  var body: some View {
    Menu {
      ForEach(Discipline.allCases, id: \.self) { scope in
        Button {
          lib.changeDiscipline(scope)
        } label: {
          if scope == lib.discipline {
            Label(scope.rawValue, systemImage: "checkmark")
          } else {
            Text(scope.rawValue)
          }
        }
      }
    } label: {
      Text(lib.discipline.rawValue).font(.callout).foregroundStyle(gold)
    }.menuStyle(.borderlessButton).fixedSize().help("Choose a discipline")
  }
}

struct BookmarkButton: View {
  @EnvironmentObject var lib: Library
  let w: Work
  var body: some View {
    let marked = lib.archive.bookmarks?.contains(w.workID) == true
    Tool(
      marked ? "bookmark.fill" : "bookmark",
      marked ? "Remove bookmark" : "Bookmark without downloading", marked
    ) {
      lib.toggleBookmark(w)
    }
  }
}

struct SourceCredit: View {
  let credit: SourceFile.Credit
  let source: URL?

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text("Image · " + credit.name)
      HStack {
        if let source, source != credit.terms { Link("Source record ↗", destination: source) }
        Link(credit.license + " ↗", destination: credit.terms)
      }
    }.font(.caption).foregroundStyle(soft).tint(gold)
  }
}

struct PhotoCredit: View {
  let photo: Photograph
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(photo.label + " · " + photo.credit).lineLimit(3)
      HStack {
        Link("Wikimedia Commons ↗", destination: photo.source)
        Link(photo.license + " ↗", destination: photo.terms)
      }
    }.font(.caption).foregroundStyle(soft).tint(gold)
  }
}

struct ViewStrip: View {
  @EnvironmentObject var lib: Library
  let w: Work
  var right = false
  var body: some View {
    if lib.viewCount(w) > 1 {
      HStack(spacing: 8) {
        ForEach(Array(lib.availableViews(w).enumerated()), id: \.element.id) { index, work in
          let label = work.photo?.label ?? "View \(index + 1)"
          Button {
            if right { lib.pair = work } else { lib.active = work }
          } label: {
            VStack(spacing: 6) {
              Artwork(w: work, size: 240)
                .frame(height: 52).clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                  RoundedRectangle(cornerRadius: 5).strokeBorder(
                    w == work ? gold : dim, lineWidth: 2))
              Text(label).font(.caption).lineLimit(1)
                .foregroundStyle(w == work ? gold : soft)
            }.frame(maxWidth: 106)
          }.buttonStyle(.plain).help(label + " · " + (work.photo?.credit ?? work.museum))
        }
      }.padding(10).background(.black.opacity(0.83), in: RoundedRectangle(cornerRadius: 12))
    }
  }
}

struct ConnectionCard: View {
  @EnvironmentObject var lib: Library
  @State private var offset = 0
  let date: Date
  var body: some View {
    let links = lib.connections
    let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
    let index = ((lib.taste.picks.isEmpty ? day : day % 3) + offset) % links.count
    let link = links[index]
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 12) {
        Kicker("In conversation   /   \(index + 1) of \(links.count)")
        Text(link.heading).font(serif(26)).lineLimit(2).minimumScaleFactor(0.8)
        Text(link.question).foregroundStyle(soft).lineSpacing(3).lineLimit(3)
        HStack {
          Pill(label: "Look together", icon: "rectangle.split.2x1") {
            lib.showConnection(link)
          }
          Button("Another pair") { offset += 1 }.buttonStyle(.plain).foregroundStyle(gold)
        }.fixedSize()
      }.padding(20).frame(width: 340, alignment: .leading)
      Button {
        lib.showConnection(link)
      } label: {
        HStack(spacing: 3) {
          Artwork(w: link.art, size: 920)
          Artwork(w: link.place, size: 920)
        }.contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityLabel("Compare these works")
    }.frame(height: 206).background(surface).clipShape(RoundedRectangle(cornerRadius: 14))
  }
}

struct IdeaShelf: View {
  @EnvironmentObject var lib: Library
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text("Explore by idea").font(serif(27))
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
        ForEach(CatalogIndex.ideas, id: \.self) { idea in
          Button {
            lib.browse(.idea(idea))
          } label: {
            HStack {
              Text(idea).font(.system(size: 15))
              Spacer()
              Image(systemName: "arrow.up.right").foregroundStyle(gold)
            }.padding(12).background(surface, in: RoundedRectangle(cornerRadius: 9))
          }.buttonStyle(.plain)
        }
      }
    }
  }
}

// The canvases remain independently zoomable. Give the prompt its own space
// beneath them so it never hides the edges a comparison asks you to study.
struct ConversationFooter: View {
  @EnvironmentObject var lib: Library
  let link: Connection
  let left, right: Work
  func follow(_ w: Work) -> some View {
    Button {
      lib.open(w, w.building == nil ? lib.feature : Architecture.covers)
      lib.panel = true
    } label: {
      HStack {
        Text(w.title).lineLimit(1)
        Image(systemName: "arrow.up.right")
      }.foregroundStyle(gold)
    }.buttonStyle(.plain).help("Explore " + w.title)
  }
  var body: some View {
    VStack(spacing: 12) {
      if lib.connectionRevealed {
        HStack {
          follow(left)
          Spacer()
          Kicker(link.kind)
          Spacer()
          follow(right)
        }
        Text(link.explanation).lineSpacing(3).multilineTextAlignment(.center)
          .font(.system(size: 16)).frame(maxWidth: 800)
        if let photo = left.photo ?? right.photo {
          HStack(spacing: 8) {
            Text(photo.label + " · " + photo.credit)
            Link(photo.license, destination: photo.terms)
            Link("Source ↗", destination: photo.source)
          }.font(.caption).foregroundStyle(soft).tint(gold)
        }
      } else {
        Text(link.question).font(serif(24)).multilineTextAlignment(.center)
      }
      HStack(spacing: 12) {
        Pill(
          label: lib.connectionRevealed ? "Hide connection" : "Reveal connection",
          icon: lib.connectionRevealed ? "eye.slash" : "eye", primary: true
        ) {
          lib.connectionRevealed.toggle()
        }
        Pill(label: "Another pair", icon: "arrow.right") { lib.nextConnection() }
      }
    }.padding(.horizontal, 28).padding(.vertical, 16).frame(maxWidth: .infinity).background(surface)
  }
}

struct LinkedWorks: View {
  @EnvironmentObject var lib: Library
  let w: Work
  var body: some View {
    if !w.links.isEmpty && lib.discipline == .all {
      Divider()
      Kicker(w.building == nil ? "Beyond the canvas" : "Through a painter’s eyes")
      ForEach(w.links) { link in
        let other = link.counterpart(w)
        Button {
          lib.showConnection(link, from: w)
        } label: {
          HStack(spacing: 12) {
            Artwork(w: other).frame(width: 76, height: 72).clipShape(
              RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 5) {
              Text(link.heading).font(serif(18))
              Text(other.title).font(.caption).foregroundStyle(soft)
              Text("Compare →").foregroundStyle(gold)
            }
          }.contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
    }
  }
}
