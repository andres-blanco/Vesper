import SwiftUI

struct Welcome: View {
  @EnvironmentObject var lib: Library
  @State private var inspecting = false
  var step: Int { lib.setupStep ?? 0 }
  private var savedLabel: some View {
    Label(
      lib.saveFailed ? "Couldn’t save changes" : "Saved on this Mac",
      systemImage: lib.saveFailed ? "exclamationmark.triangle" : "checkmark.circle"
    ).foregroundStyle(lib.saveFailed ? gold : soft)
  }
  var body: some View {
    GeometryReader { g in
      let inset = max(40, g.size.width * 0.065)
      let compact = g.size.height < 710
      let buttonScale = min(1.36, max(1, min(g.size.width / 1410, g.size.height / 870)))
      ZStack(alignment: .leading) {
        ink
        if step == 0 {
          let venice = lib.record("photo-202765216")!
          HStack(spacing: 2) {
            Artwork(w: lib.record("437853")!, size: 2000)
              .frame(width: g.size.width * 0.61)
            Artwork(w: venice, size: 1400)
          }
          LinearGradient(
            colors: [.black.opacity(0.80), .black.opacity(0.54), .clear], startPoint: .leading,
            endPoint: .trailing)
          LinearGradient(
            colors: [.black.opacity(0.24), .clear, .black.opacity(0.54)], startPoint: .top,
            endPoint: .bottom)
          VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 10) {
              VesperMark().fill(gold).frame(width: 34, height: 30).accessibilityHidden(true)
              Text("Vesper").font(serif(30)).tracking(-0.6)
            }
            Text("Learn to see\nart and architecture.").font(
              serif(min(106, min(g.size.height * 0.105, g.size.width * 0.063)))
            )
            .tracking(-1.6).lineSpacing(-4)
            Text(
              "Choose the paintings and buildings that draw you in. Follow a line, a color or a quality of light from a canvas into a city."
            ).lineSpacing(6).font(.system(size: 18 * buttonScale)).foregroundStyle(
              paper.opacity(0.86)
            ).frame(
              width: 430 * buttonScale, alignment: .leading)
            Pill(
              label: "Find my starting point", icon: "arrow.right", primary: true,
              scale: buttonScale
            ) {
              lib.nextSetup()
            }.padding(.top, 12)
          }.padding(.leading, inset)
          HStack {
            Text("J. M. W. Turner   ·   Venice")
            Spacer()
            Text(venice.title + "   ·   " + (venice.photo?.credit ?? ""))
          }.font(.callout).foregroundStyle(.white.opacity(0.86))
            .padding(32).frame(maxHeight: .infinity, alignment: .bottom)
        } else if step <= 3 {
          let ids = step == 1 ? lib.roundOne : step == 2 ? lib.roundTwo : lib.roundThree
          let gap = min(22, max(10, g.size.width * 0.009))
          VStack(alignment: .leading, spacing: compact ? 12 : 18) {
            Kicker(
              [
                "01   /   First impressions", "02   /   Visual connections",
                "03   /   New directions",
              ][step - 1])
            Text(
              [
                "What draws you in?", "What keeps catching your eye?",
                "Which of these surprises you?",
              ][step - 1]
            )
            .font(serif(min(60, max(34, min(g.size.width * 0.035, g.size.height * 0.059)))))
            Text(
              step == 1
                ? "Choose as many as you like. Your picks shape your guide and stay separate from your collection."
                : step == 2
                  ? "Look for a color, shape or rhythm you keep coming back to."
                  : "Try something further afield. Pick anything you would like to spend more time with."
            )
            .font(.system(size: min(19, max(15, g.size.width * 0.011)))).foregroundStyle(soft)
            GeometryReader { space in
              let h = (space.size.height - gap) / 2
              LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: gap), count: 5),
                spacing: gap
              ) {
                ForEach(ids, id: \.self) { id in
                  if let work = lib.record(id) { PickWork(w: work, height: h) }
                }
              }
            }
            HStack(spacing: 14) {
              Text("\(lib.draft.picks.count) selected")
              savedLabel
              Spacer()
              Pill(label: "Continue", icon: "arrow.right", primary: true, scale: buttonScale) {
                lib.nextSetup()
              }
            }
          }.padding(.horizontal, max(26, g.size.width * 0.035))
            .padding(.top, compact ? 63 : max(74, g.size.height * 0.074))
            .padding(.bottom, max(18, g.size.height * 0.032))
        } else if step == 4 {
          let side = max(430, min(720, g.size.width * 0.40))
          let margin = max(34, min(90, g.size.width * 0.046))
          HStack(spacing: 0) {
            Artwork(
              w: lib.draft.picks.first.flatMap(lib.record) ?? lib.record("437153")!, size: 2400,
              focal: 0.35
            )
            .mask(
              LinearGradient(
                stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                startPoint: .leading, endPoint: .trailing))
            VStack(alignment: .leading, spacing: compact ? 10 : min(26, g.size.height * 0.021)) {
              Kicker("04    /    Your guide")
              Text("What makes you curious?").font(serif(min(side * 0.076, g.size.height * 0.056)))
              Choices(scale: min(1.3, max(1, min(g.size.width / 1320, g.size.height / 810))))
              Picker(
                "Gallery",
                selection: Binding(
                  get: { lib.draftDiscipline ?? lib.discipline },
                  set: { lib.draftDiscipline = $0 }
                )
              ) {
                ForEach(Discipline.allCases, id: \.self) { scope in Text(scope.rawValue).tag(scope)
                }
              }.pickerStyle(.segmented)
              Pill(label: "Meet my guide", icon: "arrow.right", primary: true, scale: buttonScale) {
                lib.nextSetup()
              }
              .padding(.top, 10)
            }.frame(width: side, alignment: .leading).padding(.horizontal, margin).padding(.top, 50)
          }
        } else {
          let journey = lib.draftCourse
          let progress = lib.progress(journey)
          let index = progress.complete ? 0 : progress.index
          let lesson = journey.lessons[index]
          let pair = journey.id == Course.connections.id ? index / 2 * 2 : nil
          StartingPoint(
            journey: journey, lesson: lesson,
            w: lib.record(journey.lessons[pair ?? index].workID)!,
            companion: pair.flatMap { lib.record(journey.lessons[$0 + 1].workID) },
            size: g.size, inspecting: $inspecting)
        }
        if !inspecting {
          HStack(spacing: 12) {
            if step > 0 && (step > 1 || !lib.revisingProfile) {
              Tool("chevron.left", "Go back") { lib.setupStep = step - 1 }.background(
                .black.opacity(0.62), in: Circle())
            }
            Spacer()
            if step >= 4 {
              savedLabel.font(.callout)
                .padding(.horizontal, 12).frame(height: 34).background(
                  .black.opacity(0.62), in: Capsule())
            }
            let leave =
              lib.revisingProfile
              ? "Cancel changes"
              : (lib.canSkipIntroduction ? "Skip introduction" : "Finish later")
            Button(leave) { lib.leaveSetup() }.buttonStyle(.plain).padding(.horizontal, 16)
              .frame(height: 34).background(.black.opacity(0.62), in: Capsule())
          }.padding(.leading, 96).padding(.trailing, 30).padding(.top, 18)
            .frame(maxHeight: .infinity, alignment: .top)
        }
      }
    }
  }
}

struct StartingPoint: View {
  @EnvironmentObject var lib: Library
  let journey: Course
  let lesson: Lesson
  let w: Work
  let companion: Work?
  let size: CGSize
  @Binding var inspecting: Bool
  private var scale: CGFloat { min(1.5, max(0.82, min(size.width / 1320, size.height / 850))) }
  private var buttonScale: CGFloat { min(1.36, max(1, scale * 0.94)) }
  private var landscape: Bool {
    companion != nil
      || (w.proportion >= 1.03 && size.width / size.height < max(1.73, w.proportion * 1.32))
  }
  private var inset: CGFloat { max(32, min(90, size.width * 0.042)) }
  var body: some View {
    if inspecting {
      ZStack(alignment: .topTrailing) {
        HStack(spacing: 3) {
          Artwork(w: w, size: 2800, fill: false, backdrop: .black)
          if let companion { Artwork(w: companion, size: 1800, fill: false, backdrop: .black) }
        }.contentShape(Rectangle())
          .onTapGesture { inspecting = false }
        Button {
          inspecting = false
        } label: {
          Label("Back to introduction", systemImage: "arrow.down.right.and.arrow.up.left")
            .padding(.horizontal, 16).frame(height: 36).background(
              .black.opacity(0.76), in: Capsule())
        }.buttonStyle(.plain).keyboardShortcut(.cancelAction).padding(24)
      }
    } else if landscape {
      VStack(spacing: 0) {
        preview
        HStack(alignment: .center, spacing: inset) {
          reflection.frame(maxWidth: .infinity, alignment: .leading)
          invitation.frame(width: size.width * 0.39, alignment: .leading)
        }.fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, inset).padding(.vertical, 28 * scale)
      }
    } else {
      let right = min(
        max(405, size.width * (w.proportion < 0.65 ? 0.48 : 0.39)), max(480, 760 * scale))
      HStack(spacing: 0) {
        preview
        VStack(alignment: .leading, spacing: 23 * scale) {
          reflection
          Divider()
          invitation
        }.padding(.horizontal, min(inset, right * 0.105)).padding(.top, 32)
          .frame(width: right, alignment: .leading)
      }
    }
  }
  private var preview: some View {
    Button {
      inspecting = true
    } label: {
      ZStack(alignment: .bottomTrailing) {
        HStack(spacing: 3) {
          Artwork(
            w: w, size: 2800, focal: w.id == "435683" ? 0.72 : w.proportion < 0.85 ? 0.30 : 0.50)
          if let companion { Artwork(w: companion, size: 1800) }
        }
        Image(systemName: "arrow.up.left.and.arrow.down.right").font(
          .system(size: 15, weight: .medium)
        )
        .frame(width: 38, height: 38).background(.black.opacity(0.6), in: Circle()).padding(20)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityLabel("View full composition").help("View full composition")
  }
  private var reflection: some View {
    VStack(alignment: .leading, spacing: 14 * scale) {
      Kicker("Your starting point")
      Text(lib.draft.summary).font(serif((landscape ? 34 : 37) * scale)).tracking(-0.5)
        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }
  }
  private var invitation: some View {
    VStack(alignment: .leading, spacing: 11 * scale) {
      Kicker(
        journey.title + "   ·   \(journey.lessons.count) "
          + (journey.id == "seeing" ? "chapters" : "stops"))
      Text(w.title + "  ·  " + (companion?.title ?? w.artist)).font(serif(21 * scale)).lineLimit(2)
        .minimumScaleFactor(
          0.78)
      Text(lesson.look).foregroundStyle(soft).font(.system(size: max(14, 15 * scale))).lineSpacing(
        3
      ).fixedSize(horizontal: false, vertical: true)
      HStack {
        if !lib.revisingProfile {
          let p = lib.archive.tourProgress?[journey.id]
          Pill(
            label: p == nil ? "Begin journey" : p?.complete == true ? "Revisit" : "Resume",
            icon: "book", primary: true, scale: buttonScale
          ) {
            lib.finishSetup(lib.draft, start: true)
          }
        }
        Pill(
          label: !lib.revisingProfile ? "For You" : "Save choices", icon: "arrow.right",
          primary: lib.revisingProfile, scale: buttonScale
        ) { lib.finishSetup(lib.draft) }
      }.padding(.top, 6 * scale)
    }
  }
}

struct PickWork: View {
  @EnvironmentObject var lib: Library
  let w: Work
  let height: CGFloat
  @State var hover = false
  var body: some View {
    let selected = lib.draft.picks.contains(w.id)
    Button {
      if selected { lib.draft.picks.removeAll { $0 == w.id } } else { lib.draft.picks.append(w.id) }
    } label: {
      Artwork(w: w, size: 1050, focal: w.proportion < 0.8 ? 0.28 : 0.5).frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay(
          RoundedRectangle(cornerRadius: 9).strokeBorder(
            selected ? gold : hover ? paper : .clear, lineWidth: selected ? 3 : 1)
        )
        .overlay(alignment: .topTrailing) {
          if selected {
            Image(systemName: "checkmark.circle.fill").font(.title2).symbolRenderingMode(.palette)
              .foregroundStyle(ink, gold).padding(11)
          }
        }
    }.buttonStyle(.plain).onHover { hover = $0 }.accessibilityLabel(w.title).accessibilityValue(
      selected ? "Selected" : "Unselected")
  }
}

struct Choices: View {
  @EnvironmentObject var lib: Library
  var scale: CGFloat = 1
  var body: some View {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
      ForEach(Taste.topics, id: \.self) { s in
        let on = lib.draft.interests.contains(s)
        Button {
          if on { lib.draft.interests.removeAll { $0 == s } } else { lib.draft.interests.append(s) }
        } label: {
          HStack {
            Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(
              on ? gold : soft)
            Text(s).font(.system(size: 13 * scale))
            Spacer()
          }
          .padding(.horizontal, 13).frame(height: 39 * scale).background(
            on ? gold.opacity(0.15) : dim, in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain)
      }
    }
    Text("How much context would you like?").font(serif(21 * scale))
    Picker("Familiarity", selection: $lib.draft.level) {
      ForEach(Taste.levels, id: \.self) { s in Text(s).tag(s) }
    }.labelsHidden().pickerStyle(.segmented)
  }
}
