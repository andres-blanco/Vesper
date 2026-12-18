import SwiftUI

struct Chapter {
  let title: String
  let works: [String]
  let invitation: String
  let idea: String
  let question: String
  init(_ title: String, _ works: [String], _ invitation: String, _ idea: String, _ question: String)
  {
    self.title = title
    self.works = works
    self.invitation = invitation
    self.idea = idea
    self.question = question
  }
  static let all = [
    Chapter(
      "Looking slowly", [],
      "Give the painting ten quiet seconds. Where did your eye land? Now find something you missed at first.",
      "A first impression is useful evidence. Compare what drew you in with something almost hidden at the edge.",
      "What did you notice the second time that changed your first impression?"),
    Chapter(
      "Light", ["437881", "438417", "nga-45872", "437878"],
      "Find the brightest patch, then the darkest. Let your eye travel between them.",
      "Painters call the lightness or darkness of a color its value. A sudden jump in value can pull your attention toward even a small detail.",
      "If you dimmed that bright spot, where would you look instead?"),
    Chapter(
      "Composition", ["435809", "10497", "cma-153374", "10481"],
      "Trace a path through the scene. Pause each time your eye changes direction.",
      "Composition means how the parts of a picture are arranged. A diagonal edge can move you across a surface. A vertical can stop you in your tracks.",
      "Cover one side with your hand. What happens to the balance?"),
    Chapter(
      "Color", ["436535", "cma-136510", "436528", "436819"],
      "Find a color that repeats in two places. Look at the colors touching it in each place.",
      "A color can feel warmer, colder or brighter depending on what surrounds it. Try seeing each patch as part of a pair.",
      "Which two colors would you keep if you had to repaint this from memory?"),
    Chapter(
      "Symbols", ["437153", "435683", "437383", "cyclops", "436545"],
      "Pick an object or gesture that seems to carry a story. What clues support that hunch?",
      "A symbol can have several readings. Start with what is visible, then see what the title or story adds.",
      "Which part of your reading comes from the painting, and which part comes from you?"),
    Chapter(
      "Movements", ["tanguy", "klee", "485532", "438822"],
      "Find something familiar here. Then look for the detail that makes the familiar feel strange.",
      "A movement groups artists around shared questions. Labels help us compare answers, but no one picture can stand for a whole movement.",
      "What experiment would you look for in another painting from the same movement?"),
    Chapter(
      "Time and place", ["cma-113945", "cma-132015", "435728", "12127"],
      "Consider the material, dimensions and date of this work. Imagine looking at it before screens existed.",
      "Paintings have physical lives. A scroll, a panel and a large canvas each ask the viewer to stand or move differently.",
      "How would you change the way you look if the work were in front of you at its actual size?"),
    Chapter(
      "Your interpretation", [],
      "Form a one-sentence reading of this painting. Find two visible details that support it and one that complicates it.",
      "Now bring together light, arrangement, color and context. An interpretation gains strength when someone else can follow your eye through the picture.",
      "What would you want to show a friend first? Write your own short gallery label below."),
  ]
}

extension Library {
  // Keep the personal painting course and its progress independent of the two shared tours.
  func suggestedCourse(_ profile: Taste, scope: Discipline, painting: @autoclosure () -> Course?)
    -> Course?
  {
    switch profile.startingDiscipline(in: scope) {
    case .architecture: return .architecture
    case .all: return .connections
    case .painting: return painting()
    }
  }
  var startingCourse: Course? {
    suggestedCourse(taste, scope: discipline, painting: archive.journey)
  }
  var draftCourse: Course {
    suggestedCourse(draft, scope: draftDiscipline ?? discipline, painting: makeJourney(draft))!
  }

  func makeJourney(_ profile: Taste) -> Course {
    let order = ranked(profile, personal: false).map(\.id)
    let preferred = profile.picks.filter { catalog[$0]?.featured == true } + order
    var used = Set<String>()
    var lessons = [Lesson]()
    for (i, c) in Chapter.all.enumerated() {
      if let prior = archive.journey, let progress = archive.tourProgress?[prior.id],
        i <= progress.index, prior.lessons.indices.contains(i),
        record(prior.lessons[i].workID) != nil, !used.contains(prior.lessons[i].workID)
      {
        let previous = prior.lessons[i]
        used.insert(previous.workID)
        lessons.append(previous)
        continue
      }
      let pool = c.works.isEmpty ? preferred : preferred.filter { c.works.contains($0) }
      guard let id = pool.first(where: { !used.contains($0) }), let w = record(id) else { continue }
      used.insert(id)
      let context: String
      if i == 5 {
        context = (styles[w.movement] ?? w.movement) + "\n\n" + w.text
      } else if i == 6 {
        context = [w.museum, w.size, w.text].filter { !$0.isEmpty }.joined(separator: "\n\n")
      } else {
        context = w.text
      }
      let question =
        profile.level == Taste.levels[2]
        ? c.question + " Which other work would challenge that reading?" : c.question
      let start = profile.level == Taste.levels[0] ? c.idea + "\n\n" : ""
      lessons.append(Lesson(id, c.title, c.invitation, start + context, question))
    }
    return Course(
      id: "seeing", title: "Learning to see",
      introduction:
        "Eight short chapters, from your first impression to an interpretation of your own. Pause after any painting and return when you like.",
      lessons: lessons,
      takeaway:
        "Next time a painting catches your attention, spend a moment with it before reading its label. Follow a line, compare two colors, then ask what the context changes."
    )
  }
  func closer(_ w: Work) {
    open(w, [w])
    looking = true
    revealed = false
    panel = true
  }
  func revealReading(_ w: Work) {
    revealed = true
    if archive.understood?.contains(w.id) != true {
      archive.understood = (archive.understood ?? []) + [w.id]
      write()
    }
  }
  func promptFor(_ w: Work) -> String {
    switch w.id {
    case "435683":
      return
        "Follow the little boat toward the trees. Which shape on the island seems to echo the standing figure?"
    case "437153":
      return
        "Stay with the two faces for a moment. Now look down at the bottom edge. What just changed?"
    case "cyclops":
      return "Find the eye, then the small figure among the flowers. Who can see whom?"
    case "cma-136510":
      return "Where is the horizon? Look for a clue that tells you which way is up."
    case "436535":
      return
        "Trace the wheat, then a cloud, with your eyes. Where does the same motion appear twice?"
    case "437881":
      return "Look for light from the window in three different materials. Where does it soften?"
    case "438417": return "Look past the figures to the moon. How do the branches guide your eye?"
    case "tanguy": return "Find a shadow. Can you name the thing that casts it?"
    case "cma-113945":
      return
        "Magnify the right edge, then pan slowly toward the left. Where does the mountain disappear?"
    case "10480":
      return
        "Travel down the arc of the rainbow. Which part of the coast does it invite you to visit?"
    case "436819":
      return "Trace the edge of the dress. Where does the figure begin to blend into the room?"
    case "438822": return "Find the lion. Which shapes in the foliage helped hide it from you?"
    case "437383": return "Look closely at Pandora’s hands. What do you imagine she will do next?"
    case "437853":
      return "Follow a building down to the water. Where does its reflection lose its edges?"
    case "436528":
      return
        "Pick one blue contour. Does it tell you more about a petal or the empty space beside it?"
    case "12127":
      return
        "Compare the angle of the face with the turn of the shoulders. How relaxed is this pose?"
    case "10481":
      return "Find a tiny human presence. How big do the mountains look once you have seen it?"
    case "435671": return "Look at the hands before the faces. Which gesture seems to speak first?"
    case "436545": return "Follow the thread down to the bird. Who else is watching it?"
    case "435809":
      return "Find someone eating and someone working. What separates these two groups?"
    case "437378":
      return
        "Look at the base of the vase, then the uppermost flower. Where does the bouquet feel weightless?"
    case "437380": return "Trace the horses through the air. What gives their movement a direction?"
    case "10497":
      return
        "Where does the storm end? Follow the bend in the river back toward the dark foreground."
    case "437878":
      return "Imagine walking through the open door. Which object would you pass first?"
    case "436449":
      return "Follow the floorboards toward the women. Does the floor feel level beneath you?"
    case "437854": return "How many marks does it take for a boat to emerge from the spray?"
    case "437382": return "Where do the flowers seem to fade into the pink behind them?"
    case "435684":
      return
        "Look past the trees toward the distant hill. How does the color change as the land recedes?"
    case "438816":
      return "Trace a branch against the light. Does the sky look warmer through the trees?"
    case "436451":
      return "Follow a tree trunk from the ground up. How many bands of color does it cross?"
    case "435728":
      return "Which gestures direct your eye toward the bed? Find a face turned away from it."
    case "436533":
      return "Compare the brush marks on the floor and on the leather. Which surface feels rougher?"
    case "11080":
      return "Look around the border before you look at the falls. How does it change the view?"
    case "klee": return "Find the clock and a fish. What kind of space could hold both?"
    case "cma-132015":
      return
        "Which did you see first, the poet or the branches? Compare the darkness of their outlines."
    case "cma-153374":
      return "Look at the figures on both sides of the white wall. What carries your eye across it?"
    case "nga-45872":
      return "How many trees can you make out? Try counting again from a little farther away."
    default:
      let options = [
        "Which edge looks sharpest? Compare it to the softest edge you can find.",
        "Where did you look first? Find a much smaller detail that competes for your attention.",
        "Pick one color. Where does it appear again, and how does it connect those places?",
        "Look at each corner in turn. Which one changes your sense of the whole picture?",
      ]
      return options[w.id.utf8.reduce(0) { $0 + Int($1) } % options.count]
    }
  }
}

struct CloserReading: View {
  @EnvironmentObject var lib: Library
  @ObservedObject var lens: Lens
  let w: Work
  var body: some View {
    Kicker("A closer look")
    Text(lib.promptFor(w)).font(serif(22)).lineSpacing(4)
    HStack {
      ForEach(w.points.indices, id: \.self) { i in
        Button("Detail \(i+1)") { lens.focus(w.points[i]) }
      }
      Button("Whole") { lens.fit() }
    }.disabled(lens.image == nil)
    if lib.revealed {
      Divider()
      Kicker("One way to see it")
      Text(w.text).lineSpacing(5).font(.system(size: 15))
      if let context = styles[w.movement] { Text(context).foregroundStyle(soft).lineSpacing(4) }
      Button("About this work & notes") { lib.looking = false }
    } else {
      Pill(label: "Show me what to notice", icon: "eye", primary: true) {
        withAnimation { lib.revealReading(w) }
      }
    }
  }
}
