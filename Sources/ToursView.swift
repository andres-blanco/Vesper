import SwiftUI

struct ToursView: View {
  @EnvironmentObject var lib: Library
  @State private var deleting: Course?

  var body: some View {
    let courses = lib.visibleCourses
    let suggested = lib.startingCourse.flatMap { lib.progress($0).complete ? nil : $0 }
    let lead = lib.unfinished ?? suggested ?? courses.first { !lib.progress($0).complete } ?? courses.first
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        TourPlanner()
        if let lead {
          TourCard(tour: lead, featured: true) { deleting = lead }
          if courses.count > 1 {
            Text("More tours").font(serif(25)).padding(.top, 6)
            LazyVGrid(
              columns: [
                GridItem(.adaptive(minimum: 335, maximum: 540), spacing: 20, alignment: .top)
              ], spacing: 26
            ) {
              ForEach(courses.filter { $0.id != lead.id }) { course in
                TourCard(tour: course, featured: false) { deleting = course }
              }
            }
          }
        }
      }.padding(.horizontal, 34).padding(.top, 8).padding(.bottom, 40)
    }.alert(
      "Delete this tour?",
      isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
      presenting: deleting
    ) { tour in
      Button("Delete", role: .destructive) {
        lib.archive.courses?.removeAll { $0.id == tour.id }
        lib.archive.tourProgress?[tour.id] = nil
        lib.write()
      }
      Button("Cancel", role: .cancel) {}
    } message: { tour in
      Text("Remove “\(tour.title)” and its progress? Saved images and notes will remain.")
    }
  }
}

private struct TourPlanner: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  @FocusState private var promptFocused: Bool
  let suggestions = [
    "Surrealism for beginners", "A history of art movements", "How painters use light",
    "Myth and symbolism", "Frank Lloyd Wright", "Venice", "Venice architecture and painters",
    "Light in painting and architecture", "How to read a building",
  ]
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 24) {
        Text("Guided tours").font(serif(30)).fixedSize()
        Spacer(minLength: 0)
        HStack(spacing: 14) {
          Image(systemName: "map").foregroundStyle(gold)
          TextField(
            "Plan a tour around an artist, place or idea…", text: $guide.coursePrompt,
            axis: .vertical
          )
          .textFieldStyle(.plain).font(.system(size: 14)).lineLimit(1...3)
          .focused($promptFocused)
          .onChange(of: guide.coursePrompt) { _, _ in
            if !guide.planning { guide.courseStatus = "" }
          }
          // The numeric keypad sends a separate Enter character.
          .onKeyPress(keys: [.return, "\u{3}"], phases: .down) { press in
            guard press.modifiers.intersection([.shift, .option, .control, .command]).isEmpty
            else { return .ignored }
            guide.makeTour(lib)
            return .handled
          }
          .disabled(guide.planning)
          if !guide.planning {
            Menu("Try a topic") {
              ForEach(suggestions, id: \.self) { s in
                Button(s) {
                  guide.coursePrompt = s
                  promptFocused = true
                }
              }
            }.menuStyle(.borderlessButton).fixedSize()
          }
          if guide.planning {
            Pill(label: "Cancel", icon: "xmark") { guide.cancelTour() }
          } else if guide.hasSignIn && !guide.coursePrompt.isEmpty {
            Pill(label: "Create tour", icon: "sparkles", primary: true) { guide.makeTour(lib) }
              .disabled(
                guide.busy || guide.answering
                  || guide.coursePrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          } else if !guide.coursePrompt.isEmpty {
            Pill(label: "Connect ChatGPT", icon: "person.crop.circle", primary: true) {
              lib.settings = true
            }
          }
        }.padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 46)
          .background(surface, in: RoundedRectangle(cornerRadius: 10))
          .overlay(
            RoundedRectangle(cornerRadius: 10).strokeBorder(
              promptFocused ? gold.opacity(0.55) : dim
            ).allowsHitTesting(false))
      }
      if guide.planning || (!guide.coursePrompt.isEmpty && !guide.courseStatus.isEmpty) {
        HStack {
          if guide.planning { ProgressView().controlSize(.small) }
          Text(guide.courseStatus).foregroundStyle(gold).textSelection(.enabled)
        }
      }
      if promptFocused || !guide.coursePrompt.isEmpty || guide.planning {
        HStack(alignment: .top) {
          Text(
            "Custom tours use your ChatGPT plan. OpenAI receives your topic, learning preferences and public catalog descriptions. Outside Painting mode, names and image metadata may be looked up on Wikidata and Wikimedia Commons."
          ).font(.callout).foregroundStyle(soft)
          Spacer()
          if guide.hasSignIn {
            Link("Manage ChatGPT usage", destination: usageURL).fixedSize()
          }
        }
      }
    }
  }
}

struct StopMenu: View {
  @EnvironmentObject var lib: Library
  let tour: Course
  var body: some View {
    Menu(tour.id == "seeing" ? "Chapters" : "Stops") {
      ForEach(tour.lessons.indices, id: \.self) { n in
        let name = "\(n + 1). " + tour.lessons[n].heading
        Button {
          lib.start(tour, at: n)
        } label: {
          if let position = lib.archive.tourProgress?[tour.id], !position.complete,
            n == position.index
          {
            Label(name, systemImage: "bookmark.fill")
          } else {
            Text(name)
          }
        }
      }
    }.menuStyle(.borderlessButton).fixedSize()
  }
}

private struct TourCard: View {
  @EnvironmentObject var lib: Library
  let tour: Course
  let featured: Bool
  let delete: () -> Void
  @State private var hover = false

  // The personal journey often opens with Redon too. Give the two tours distinct covers.
  private func cover(at step: Int, started: Bool) -> Work? {
    if !started && tour.id == Course.dreams.id { return lib.record("klee") }
    guard tour.lessons.indices.contains(step) else { return nil }
    return lib.record(tour.lessons[step].workID)
  }

  var body: some View {
    let progress = lib.progress(tour)
    let started =
      lib.archive.tourProgress?[tour.id] != nil && !progress.complete
      && tour.lessons.indices.contains(progress.index)
    let step = started ? progress.index : 0
    let count = tour.lessons.count
    let length = count == 1 ? "1 stop" : "\(count) stops"
    let open = { lib.start(tour, at: step) }
    let layout =
      featured
      ? AnyLayout(HStackLayout(spacing: 0))
      : AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
    layout {
      if let work = cover(at: step, started: started) {
        Button(action: open) {
          Artwork(w: work, size: featured ? 1500 : 800, focal: work.proportion < 1 ? 0.28 : 0.43)
            .frame(height: featured ? nil : 174)
            .clipShape(RoundedRectangle(cornerRadius: featured ? 0 : 10))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Open " + tour.title)
      }
      VStack(alignment: .leading, spacing: featured ? 14 : 9) {
        HStack(spacing: 8) {
          Kicker(
            started
              ? "Continue  ·  Stop \(step + 1) of \(count)"
              : (progress.complete
                ? "Finished" : tour.isAI ? "AI tour" : featured ? "Start here" : "Vesper") + "  ·  "
                + length)
          Spacer()
          if tour.isAI {
            Button(action: delete) { Image(systemName: "trash") }
              .buttonStyle(.plain).foregroundStyle(soft).help("Delete tour").accessibilityLabel(
                "Delete tour")
          }
        }
        Button(action: open) {
          VStack(alignment: .leading, spacing: featured ? 12 : 6) {
            Text(tour.title).font(serif(featured ? 37 : 23)).foregroundStyle(hover ? gold : paper)
              .lineLimit(2).minimumScaleFactor(0.76)
            Text(started ? tour.lessons[step].look : tour.introduction)
              .font(.system(size: featured ? 15 : 13)).lineSpacing(3).foregroundStyle(soft)
              .lineLimit(featured ? 4 : 3).fixedSize(horizontal: false, vertical: true)
              .frame(minHeight: featured ? nil : 35, alignment: .topLeading)
          }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).help(started ? tour.lessons[step].look : tour.introduction)
        if started {
          TourPosition(tour: tour, index: step)
        }
        HStack {
          Pill(
            label: progress.complete ? "Take again" : started ? "Resume" : "Begin tour",
            icon: progress.complete ? "arrow.counterclockwise" : "arrow.right", primary: featured,
            action: open)
          Spacer()
          StopMenu(tour: tour)
        }
      }.padding(featured ? 28 : 0)
        .frame(
          minWidth: featured ? 380 : nil, maxWidth: featured ? 500 : .infinity, alignment: .leading)
    }
    .frame(minHeight: featured ? 282 : nil)
    .background(featured ? surface : .clear)
    .clipShape(RoundedRectangle(cornerRadius: featured ? 14 : 0))
    .onHover { hover = $0 }
  }
}

struct TourPosition: View {
  let tour: Course
  let index: Int
  var body: some View {
    HStack(spacing: 4) {
      ForEach(tour.lessons.indices, id: \.self) { n in
        Capsule().fill(n <= index ? gold : paper.opacity(0.16))
      }
    }.frame(height: 3).accessibilityHidden(true)
  }
}
