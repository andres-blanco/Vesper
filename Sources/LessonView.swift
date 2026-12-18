import SwiftUI

struct LessonView: View {
  @EnvironmentObject var lib: Library
  @ObservedObject var speaker: Speaker
  @ObservedObject var lens: Lens
  let w: Work
  let tour: Course
  var body: some View {
    let i = lib.progress(tour).index
    let lesson = tour.lessons[i]
    VStack(alignment: .leading, spacing: 15) {
      TourPosition(tour: tour, index: i)
      HStack {
        Kicker("Stop \(i+1) of \(tour.lessons.count)" + (tour.isAI ? " · AI guide" : ""))
        Spacer()
        if i > 0 { CompareStop() }
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(lesson.heading).font(serif(26))
        if lesson.heading != w.title { Text(w.title).font(.headline) }
        HStack(spacing: 6) {
          if w.artist != Building.uncredited {
            Button(w.artist) { lib.byArtist(w.artist) }.buttonStyle(.plain).foregroundStyle(gold)
          }
          Text(w.year).foregroundStyle(soft)
        }
      }
      if tour.isAI {
        Text(lesson.look).foregroundStyle(gold).lineSpacing(3)
      }
      if w.featured {
        LessonDetails(lens: lens, w: w)
      }
      Text(lesson.context).lineSpacing(5).font(.system(size: 14))
      HStack {
        Button {
          speaker.play([lesson.look, lesson.context, lesson.question].joined(separator: " "))
        } label: {
          Label("Listen", systemImage: "speaker.wave.2")
        }
        Button("Stop") { speaker.stop() }
        Spacer()
        if let source = w.source { Link("Source ↗", destination: source) }
      }
      Divider()
      Kicker("Your turn")
      Text(lesson.question).lineSpacing(4)
      TextField(
        "My observations…",
        text: Binding(
          get: { lib.archive.notes[w.workID] ?? "" },
          set: {
            lib.archive.notes[w.workID] = $0
            lib.write()
          }), axis: .vertical
      ).lineLimit(2...6).textFieldStyle(.roundedBorder)
      if tour.id == "surrealism" {
        Link(
          "Surrealism at MoMA ↗",
          destination: URL(string: "https://www.moma.org/collection/terms/surrealism")!)
        if i == 3 {
          Link(
            "See Dalí’s The Persistence of Memory ↗",
            destination: URL(string: "https://www.moma.org/collection/works/79018")!)
        }
      }
      if !w.medium.isEmpty { Text(w.medium).font(.caption).foregroundStyle(soft) }
      if tour.isAI {
        Text("AI-generated lesson. Check factual details against the artwork record.").font(
          .caption
        ).foregroundStyle(soft)
      }
    }
  }
}

private struct LessonDetails: View {
  @ObservedObject var lens: Lens
  let w: Work
  @State private var preview: CGImage?

  // Use a small preview even when the canvas has a very large original.
  func crop(at point: CGPoint) -> CGImage? {
    guard let preview else { return nil }
    let width = CGFloat(preview.width)
    let height = CGFloat(preview.height)
    let edge = min(width, height) * 0.24
    return preview.cropping(
      to: CGRect(
        x: max(0, min(width - edge, point.x * width - edge / 2)),
        y: max(0, min(height - edge, point.y * height - edge / 2)),
        width: edge, height: edge))
  }

  var body: some View {
    HStack(spacing: 8) {
      ForEach(w.points.indices, id: \.self) { j in
        let point = w.points[j]
        Button {
          lens.focus(point)
        } label: {
          HStack(spacing: 6) {
            if let image = crop(at: point) {
              Image(decorative: image, scale: 1).resizable().frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            Text("Detail \(j+1)").font(.callout).padding(.trailing, 7)
          }.padding(3).background(dim, in: RoundedRectangle(cornerRadius: 7))
        }.buttonStyle(.plain).help("Zoom to detail \(j+1)")
      }
      Tool("arrow.down.right.and.arrow.up.left", "Show the whole work (0)") { lens.fit() }
        .disabled(lens.status.atFit)
    }.disabled(lens.image == nil).task(id: w.id) {
      preview = try? await Pictures.shared.thumb(w, size: 700)
    }
  }
}

struct LessonFooter: View {
  @EnvironmentObject var lib: Library
  let tour: Course
  var body: some View {
    let i = lib.progress(tour).index
    HStack {
      Tool("arrow.left", "Previous stop") { lib.moveLesson(-1) }.disabled(i == 0)
      Spacer()
      StopMenu(tour: tour)
      Spacer()
      Pill(
        label: i == tour.lessons.count - 1 ? "Finish" : "Next", icon: "arrow.right", primary: true
      ) { lib.moveLesson(1) }
    }.padding(16).background(ink)
  }
}

private struct CompareStop: View {
  @EnvironmentObject var lib: Library
  var body: some View {
    Button {
      lib.comparePreviousStop()
    } label: {
      Label(lib.pair == nil ? "Compare" : "End comparison", systemImage: "rectangle.split.2x1")
        .foregroundStyle(lib.pair == nil ? soft : gold)
    }.buttonStyle(.plain).help("Compare with the previous stop (C)")
  }
}

// Keep the prompt off the canvas so that the entire work remains visible.
struct LookingBar: View {
  @EnvironmentObject var lib: Library
  let tour: Course
  var body: some View {
    let index = lib.progress(tour).index
    let last = index == tour.lessons.count - 1
    VStack(spacing: 0) {
      TourPosition(tour: tour, index: index)
      HStack(spacing: 24) {
        VStack(alignment: .leading, spacing: 9) {
          HStack(spacing: 12) {
            Kicker("Stop \(index + 1) of \(tour.lessons.count)").fixedSize()
            Text(tour.title).foregroundStyle(soft).lineLimit(1)
            StopMenu(tour: tour)
          }
          Text(tour.lessons[index].look).font(serif(21)).lineSpacing(3)
            .lineLimit(2).minimumScaleFactor(0.8)
            .textSelection(.enabled).help(tour.lessons[index].look)
        }.frame(maxWidth: .infinity, alignment: .leading)
        HStack(spacing: 10) {
          if index > 0 { CompareStop().padding(.trailing, 6) }
          Pill(label: "Reveal lesson", icon: "book", primary: true) { lib.learn(false) }
            .help("Reveal lesson (Space)")
          Tool("arrow.left", "Previous stop (←)") { lib.moveLesson(-1) }.disabled(index == 0)
          Tool(last ? "checkmark" : "arrow.right", last ? "Finish tour (→)" : "Next stop (→)") {
            lib.moveLesson(1)
          }
        }.fixedSize()
      }.padding(.horizontal, 28).frame(height: 100)
    }.background(surface)
  }
}

struct TourRecap: View {
  @EnvironmentObject var lib: Library
  @Environment(\.dismiss) var dismiss
  let tour: Course
  var body: some View {
    let works = tour.lessons.compactMap { lib.record($0.workID) }
    var seen = Set<String>()
    let annotated = works.filter {
      seen.insert($0.workID).inserted && !(lib.archive.notes[$0.workID] ?? "").isEmpty
    }
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Kicker("Tour complete")
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
      }
      Text(tour.title).font(serif(30)).lineLimit(2)
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          LazyVGrid(
            columns: Array(
              repeating: GridItem(.flexible(), spacing: 4),
              count: works.count <= 5 ? max(1, works.count) : (works.count == 6 ? 3 : 4)),
            spacing: 4
          ) {
            ForEach(works) { work in
              Button {
                dismiss()
                lib.open(work, works)
              } label: {
                Artwork(w: work, size: 480, focal: 0.34).frame(height: 94).contentShape(Rectangle())
              }.buttonStyle(.plain).help(work.title).accessibilityLabel("View " + work.title)
            }
          }.clipShape(RoundedRectangle(cornerRadius: 9))
          Text(tour.takeaway).font(serif(20)).lineSpacing(4).textSelection(.enabled)
          if !annotated.isEmpty {
            Divider()
            Kicker("Your notes")
            ForEach(annotated) { work in
              VStack(alignment: .leading, spacing: 5) {
                Text(work.title).foregroundStyle(gold)
                Text(lib.archive.notes[work.workID] ?? "").lineSpacing(3).textSelection(.enabled)
              }
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
    }.padding(26).frame(width: 610, height: works.count > 5 || !annotated.isEmpty ? 490 : 390)
      .background(surface).foregroundStyle(paper)
  }
}
