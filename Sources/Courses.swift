import SwiftUI

struct Lesson: Codable {
  let workID: String
  let heading: String
  let look: String
  let context: String
  let question: String
  init(_ id: String, _ heading: String, _ look: String, _ context: String, _ question: String) {
    workID = id
    self.heading = heading
    self.look = look
    self.context = context
    self.question = question
  }
}
struct Course: Codable, Identifiable {
  let id: String
  let title: String
  let introduction: String
  let lessons: [Lesson]
  let takeaway: String
  var prompt: String?
  var isAI: Bool { prompt != nil }
  static let dreams = Course(
    id: "surrealism", title: "How to see Surrealism",
    introduction:
      "Follow a dream from a familiar myth into a place where even the ground is uncertain. Three stops, from Redon to Tanguy.",
    lessons: [
      Lesson(
        "cyclops", "Before Surrealism",
        "Look at the enormous eye. Then search for the small figure half buried in flowers.",
        "Odilon Redon was a Symbolist. Here he used the old story of Polyphemus and Galatea to give a private feeling a visible form. This is a starting point for a question that would interest the Surrealists a decade later. What happens when an artist paints a mental image as if it occupied real space?",
        "Does the giant look threatening or vulnerable? Which detail led you there?"),
      Lesson(
        "klee", "A world without categories",
        "Find the clock, the floating fish and the flowers. Try to locate the surface of the water.",
        "In Paris in 1924, André Breton’s Surrealist manifesto proposed loosening the control of reason to explore the unconscious. Klee was a Bauhaus teacher whose work attracted the Surrealists. In this painting a single dark field lets land, water and sky coexist, much as separate places merge in a dream.",
        "What rule would you have to invent to make everything here belong?"),
      Lesson(
        "tanguy", "The convincing impossible",
        "Follow the long shadow near the right edge. Find another shadow and compare its direction.",
        "Yves Tanguy joined the Surrealist circle in Paris. By 1927 he was using the tools of believable landscape painting to make a world of unfamiliar objects feel physically present. Some Surrealists explored spontaneous marks, a practice called automatism. Tanguy shows how carefully painted surfaces could also lead viewers away from ordinary logic.",
        "Which part seems more certain to you, the light or the objects it falls on?"),
    ],
    takeaway:
      "A Surrealist image can borrow convincing light, space or texture to make an impossible encounter feel real. On your next visit, find what feels ordinary before looking for what feels strange."
  )
  static let history = Course(
    id: "history", title: "Five centuries of looking",
    introduction:
      "How did painters lead the eye from a Renaissance interior into the dream landscapes of the 1920s? A path through European painting in eight works.",
    lessons: [
      Lesson(
        "435728", "Renaissance · The room as a stage",
        "Trace the roof beams, then follow the hands gathered around the bed.",
        "Botticelli uses a compact interior to make a sacred event feel close. Renaissance artists studied how lines could suggest depth on a flat panel. Here the room also organizes a story, directing our attention to a small exchange between two people.",
        "Where do the architectural lines lead you, and where do the gestures lead you?"),
      Lesson(
        "435809", "Northern Renaissance · More than one story",
        "Begin at the meal beneath the tree. Follow a path into the distance and find someone still at work.",
        "Bruegel painted a cycle of the seasons in the sixteenth-century Low Countries. The close observation of food, tools and labor takes us out of the room and into a social landscape. Many stories can unfold here at once.",
        "Which detail tells you the most about the season?"),
      Lesson(
        "437881", "Baroque · An ordinary morning",
        "Compare the window light on linen, metal and the wall.",
        "In the seventeenth-century Dutch Republic, artists like Vermeer painted domestic life for a market that included private households. Light gives an ordinary gesture an extraordinary stillness. Trace its path as carefully as you traced the lines in Botticelli’s room.",
        "If you could keep just one highlight, which one would you save?"),
      Lesson(
        "438417", "Romanticism · A place for the viewer",
        "Look past the two men toward the moon. Now imagine the scene without them.",
        "In the early nineteenth century, Romantic artists explored landscape as a way to evoke feeling. Friedrich often placed figures with their backs to us. They give us a position from which to imagine the scene and leave their expressions to us.",
        "Are you sharing their view or watching them from a distance?"),
      Lesson(
        "438816", "Realism · Time spent looking",
        "Wait a few seconds for the dark branches to separate from one another.",
        "Rousseau was associated with the Barbizon painters who studied the forest of Fontainebleau. Their patient observation of local terrain helped make everyday landscape a subject worthy of sustained attention. Realism and Romanticism overlapped. The difference here lies partly in what the artist asks us to study.",
        "How does the mood change without a person to guide you?"),
      Lesson(
        "435683", "Symbolism · A landscape of the mind",
        "Find the tiny upright figure and compare it with the vertical cypresses.",
        "Böcklin painted several versions of this imagined island. Symbolists used visible forms to suggest ideas and emotions. The dark trees, pale figure and narrow approach evoke a passage toward death without requiring us to recognize a particular story.",
        "What changes when you read the title after looking?"),
      Lesson(
        "436535", "Post-Impressionism · A visible hand",
        "Trace the grain of the wheat, then the curves of the clouds.",
        "The label Post-Impressionism gathers different responses to Impressionism. Van Gogh’s brushstrokes describe a countryside and also record the movement of his hand. Compare those marks with the almost invisible changes of tone in Vermeer.",
        "Which direction would you move a brush to paint the sky?"),
      Lesson(
        "tanguy", "Surrealism · Unfamiliar ground",
        "Look for a shadow with an object you cannot name.",
        "Surrealism emerged in the 1920s as writers and artists sought ways to explore the unconscious. Tanguy keeps the illusion of distance that earlier painters worked so hard to develop. What occupies that space is far less certain.",
        "What survived the journey from Botticelli’s room into this landscape?"),
    ],
    takeaway:
      "These movements overlap. Think of each as a way of asking a different question about space, light and what a painting can make you imagine."
  )
  static let starters = [dreams, history]
}
struct TourProgress: Codable {
  var index = 0
  var complete = false
}
struct TourResponse: Decodable {
  let title: String
  let introduction: String
  let lessons: [Lesson]
  let takeaway: String
  static func parse(_ reply: String, prompt: String, eligible: Set<String>) throws
    -> Course
  {
    let invalid = Problem.reason(
      "The guide couldn’t build a tour from the available works. Try again or broaden the topic."
    )
    guard let first = reply.firstIndex(of: "{"), let last = reply.lastIndex(of: "}"), first < last,
      let result = try? JSONDecoder().decode(Self.self, from: Data(reply[first...last].utf8)),
      !result.lessons.isEmpty, Set(result.lessons.map(\.workID)).count == result.lessons.count,
      !result.title.isEmpty, !result.introduction.isEmpty, !result.takeaway.isEmpty,
      result.lessons.allSatisfy({
        eligible.contains($0.workID) && !$0.heading.isEmpty && !$0.look.isEmpty
          && !$0.context.isEmpty && !$0.question.isEmpty
      })
    else { throw invalid }
    return Course(
      id: UUID().uuidString, title: result.title, introduction: result.introduction,
      lessons: result.lessons, takeaway: result.takeaway, prompt: prompt)
  }
}

extension Library {
  var courses: [Course] {
    let saved = (archive.courses ?? []).filter { tour in
      tour.lessons.allSatisfy { record($0.workID) != nil }
    }
    return [archive.journey].compactMap { $0 } + saved + sources.files.flatMap { $0.tours ?? [] }
      + [Course.connections, Course.architecture] + Course.starters
  }
  var course: Course? {
    guard let tourID else { return nil }
    return courses.first { $0.id == tourID }
  }
  func record(_ id: String) -> Work? {
    return catalog[id] ?? archive.discovered?[id]
  }
  func progress(_ tour: Course) -> TourProgress {
    guard let saved = archive.tourProgress?[tour.id], tour.lessons.indices.contains(saved.index)
    else { return TourProgress() }
    return saved
  }
  func remember(_ tour: Course, _ step: Int, complete: Bool = false) {
    if archive.tourProgress == nil { archive.tourProgress = [:] }
    archive.latestTour = tour.id
    archive.tourProgress?[tour.id] = TourProgress(index: step, complete: complete)
    write()
  }
  func start(_ tour: Course, at step: Int) {
    let paintings = tour.lessons.compactMap { record($0.workID) }
    guard paintings.count == tour.lessons.count, paintings.indices.contains(step) else {
      problem = "A work in this tour is unavailable."
      return
    }
    open(paintings[step], paintings)
    tourID = tour.id
    remember(tour, step)
  }
  func comparePreviousStop() {
    guard let tour = course else { return }
    let previous = progress(tour).index - 1
    guard tour.lessons.indices.contains(previous) else { return }
    pair = pair == nil ? record(tour.lessons[previous].workID) : nil
  }
  func moveLesson(_ delta: Int) {
    guard let tour = course else { return }
    let current = progress(tour).index
    if delta > 0, tour.id == "seeing", tour.lessons.indices.contains(current) {
      let concept = tour.lessons[current].heading
      if archive.studied?.contains(concept) != true {
        archive.studied = (archive.studied ?? []) + [concept]
      }
    }
    let step = current + delta
    if step == tour.lessons.count {
      remember(tour, step - 1, complete: true)
      close()
      switchSection(tour.id == "seeing" ? "For You" : "Tours")
      finishedTour = tour
      return
    }
    guard tour.lessons.indices.contains(step), let painting = record(tour.lessons[step].workID)
    else { return }
    pair = nil
    active = painting
    panel = false
    ask = false
    remember(tour, step)
  }

  var priorTourWorks: Set<String> {
    var used = Set(archive.recent ?? []).union(archive.understood ?? [])
    for tour in courses {
      if tour.isAI {
        used.formUnion(tour.lessons.map(\.workID))
      } else if let progress = archive.tourProgress?[tour.id] {
        // A built-in tour being available doesn't mean the reader has started it.
        let count = progress.complete ? tour.lessons.count : max(0, progress.index + 1)
        let stops = tour.lessons.prefix(count)
        used.formUnion(stops.map(\.workID))
      }
    }
    return used
  }
}
