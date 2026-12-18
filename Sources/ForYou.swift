import SwiftUI

extension Library {
  func paintingToday(_ date: Date) -> Work {
    let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
    let pool = ranked(taste, personal: false).filter {
      !taste.picks.contains($0.id) && $0.proportion < 3.2
    }
    guard !pool.isEmpty else { return feature[0] }
    if taste.interests.contains("Surprise me") || taste.picks.isEmpty && taste.interests.isEmpty {
      return pool[day % pool.count]
    }
    // Alternate familiar subjects with a less obvious connection every third day.
    let count = min(14, pool.count)
    if day % 3 == 0 && pool.count > count {
      return pool[count + (day / 3) % (pool.count - count)]
    }
    return pool[(day - day / 3) % count]
  }
  var unfinished: Course? {
    let open = visibleCourses.filter {
      archive.tourProgress?[$0.id] != nil && !progress($0).complete
    }
    return open.first { $0.id == archive.latestTour } ?? open.first
  }
}

struct ForYou: View {
  @EnvironmentObject var lib: Library
  @Environment(\.scenePhase) var phase
  @State var now = Date()
  var body: some View {
    let day = lib.paintingToday(now)
    let buildings = lib.connections.reduce(into: [Work]()) { list, link in
      if !list.contains(link.place) { list.append(link.place) }
    }
    let anchor = lib.archive.saved.first ?? lib.taste.picks.first.flatMap(lib.record)
    GeometryReader { g in
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 22) {
            if lib.pausedIntroduction {
              HStack(spacing: 14) {
                Image(systemName: "bookmark").foregroundStyle(gold)
                Text(
                  lib.saveFailed
                    ? "Couldn’t save your introduction." : "Your introduction is saved."
                ).font(serif(21))
                Spacer()
                Pill(label: "Resume introduction", icon: "arrow.right") { lib.resumeIntroduction() }
              }
            }
            let buildingDay = Calendar.current.ordinality(of: .day, in: .era, for: now) ?? 0
            DailyArtwork(
              w: lib.taste.startingDiscipline(in: lib.discipline) == .architecture
                ? buildings[buildingDay % buildings.count] : day
            )
            .frame(height: max(310, min(g.size.width * 0.39, g.size.height * 0.54)))
            if let path = lib.unfinished ?? lib.startingCourse {
              ContinuePath(tour: path)
            }
            if lib.discipline == .all { ConnectionCard(date: now) }
            IdeaShelf()
            if lib.discipline != .painting {
              Suggestions(
                title: "Architecture for you", works: Array(buildings.prefix(4)), anchor: nil)
                .id(Library.HomeAnchor.buildings)
              Pill(label: "Explore buildings", icon: "arrow.right") {
                lib.changeDiscipline(.architecture)
                lib.switchSection("Explore")
              }
            }
            if lib.discipline != .architecture {
              PersonalSelection(day: day, viewport: g.size).id(Library.HomeAnchor.selection)
            }
            if let anchor, lib.discipline.includes(anchor), anchor.artist != "Unidentified artist" {
              let more = Array(
                lib.all.lazy.filter { !$0.featured && $0.artist == anchor.artist }.prefix(4))
              if !more.isEmpty {
                Suggestions(title: "More by " + anchor.artist, works: more, anchor: nil)
                Button("See all works by " + anchor.artist) { lib.byArtist(anchor.artist) }
              }
            }
            let recent = (lib.archive.recent ?? []).compactMap(lib.resolve).filter(
              lib.discipline.includes)
            if !recent.isEmpty {
              Suggestions(
                title: "Recently viewed", works: Array(recent.prefix(4)),
                anchor: nil
              )
            }
            Pill(label: "Browse all tours", icon: "arrow.right") { lib.switchSection("Tours") }
          }.padding(.horizontal, 34).padding(.top, 8).padding(.bottom, 60).id(
            Library.HomeAnchor.today)
        }.scrollIndicators(.never)
          .task(id: lib.homeAnchor) {
            guard let anchor = lib.homeAnchor else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            proxy.scrollTo(anchor, anchor: .top)
            lib.homeAnchor = nil
          }
      }
    }.onChange(of: phase) { _, new in if new == .active { now = Date() } }
      .task {
        while !Task.isCancelled {
          do {
            try await Task.sleep(for: .seconds(60))
            now = Date()
          } catch { return }
        }
      }
  }
}

struct DailyArtwork: View {
  @EnvironmentObject var lib: Library
  let w: Work
  var body: some View {
    GeometryReader { g in
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: g.size.height < 350 ? 9 : 13) {
          HStack(spacing: 10) {
            Image(systemName: "sun.horizon").foregroundStyle(gold)
            Kicker(w.building == nil ? "Today’s painting" : "Today’s building")
          }
          Text(w.title.components(separatedBy: ", from a ").first ?? w.title).font(
            serif(min(68, max(36, min(g.size.height * 0.119, g.size.width * 0.039))))
          ).lineLimit(3).minimumScaleFactor(0.56).help(w.title)
          HStack(spacing: 0) {
            ArtistName(name: w.artist)
            if !w.year.isEmpty { Text("   ·   " + w.year) }
          }.foregroundStyle(soft).lineLimit(1)
          Text(w.building == nil ? lib.promptFor(w) : w.text).lineSpacing(4).font(
            .system(size: min(22, max(16, g.size.width * 0.012)))
          ).foregroundStyle(
            paper.opacity(0.9)
          ).fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 9) {
            Pill(label: "A closer look", icon: "eye", primary: true) {
              if w.building == nil {
                lib.closer(w)
              } else {
                lib.open(w, Architecture.covers)
                lib.panel = true
              }
            }
            Tool("arrow.up.left.and.arrow.down.right", "View work") {
              lib.open(w, w.building == nil ? lib.feature : Architecture.covers)
            }
            SaveButton(w: w)
          }
          .padding(.top, g.size.height < 350 ? 2 : 10)
        }.padding(g.size.width < 1000 ? 22 : 32).frame(
          width: max(350, min(680, g.size.width * 0.39)), alignment: .leading)
        Button {
          lib.open(w, w.building == nil ? lib.feature : Architecture.covers)
        } label: {
          Artwork(w: w, size: 1550, focal: w.proportion < 0.85 ? w.points.first?.y ?? 0.34 : 0.5).contentShape(
            Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("View " + w.title)
      }.background(surface)
    }.clipShape(RoundedRectangle(cornerRadius: 14))
  }
}
struct ContinuePath: View {
  @EnvironmentObject var lib: Library
  let tour: Course
  var body: some View {
    let p = lib.progress(tour)
    let started = lib.archive.tourProgress?[tour.id] != nil && !p.complete
    let i = started ? p.index : 0
    let lesson = tour.lessons[i]
    let openLesson = { lib.start(tour, at: i) }
    HStack(spacing: 16) {
      Button(action: openLesson) {
        HStack(spacing: 16) {
          if let w = lib.record(lesson.workID) {
            Artwork(w: w, focal: 0.27).frame(width: 114, height: 86).clipShape(
              RoundedRectangle(cornerRadius: 9))
          }
          VStack(alignment: .leading, spacing: 8) {
            Kicker(
              (started ? "Continue" : "Guided journey") + "   ·   \(i+1) of \(tour.lessons.count)")
            Text(tour.title).font(serif(24)).lineLimit(1)
            Text(lesson.heading + "   ·   " + (lib.record(lesson.workID)?.artist ?? ""))
              .foregroundStyle(soft).lineLimit(1)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityHint("Open this lesson")
      StopMenu(tour: tour)
      Pill(
        label: started ? "Resume" : p.complete ? "Revisit" : "Begin", icon: "arrow.right",
        action: openLesson)
    }.padding(.trailing, 8)
  }
}
struct Suggestions: View {
  @EnvironmentObject var lib: Library
  let title: String
  let works: [Work]
  let anchor: Work?
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Divider()
      Text(title).font(serif(26)).lineLimit(1)
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: 4),
        spacing: 16
      ) {
        ForEach(works) { w in
          VStack(alignment: .leading, spacing: 7) {
            Button {
              lib.open(w, works)
            } label: {
              VStack(alignment: .leading, spacing: 7) {
                Artwork(w: w, focal: 0.32).aspectRatio(1.39, contentMode: .fit).clipShape(
                  RoundedRectangle(cornerRadius: 9))
                Text(w.title).font(.system(size: 15, weight: .medium)).lineLimit(1)
                if let anchor {
                  Text(lib.connection(w, to: anchor).1).foregroundStyle(soft).lineLimit(2)
                }
              }.frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
            if anchor == nil { ArtistName(name: w.artist).lineLimit(2) }
          }
        }
      }
    }
  }
}
