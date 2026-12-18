import SwiftUI

struct Introduction: Codable {
  var step: Int
  var answers: Taste
  var paintings: [String]
  var paused: Bool
  var revising: Bool
  var first: [String]?
  var third: [String]?
  var basis: [String: [String]]?
  var discipline: Discipline?
}

struct Taste: Codable, Equatable {
  var picks = [String]()
  var interests = [String]()
  var level = "Just beginning"
  static let levels = ["Just beginning", "I know a little", "Go deeper"]
  static let topics = [
    "Stories & myths", "Hidden symbols", "How it’s painted", "Mood & feeling", "Art in history",
    "Artists’ lives", "Architecture", "Cities & streets", "Space & materials", "Surprise me",
  ]
  var preferredBuildings: Set<String> {
    var ids = Set<String>()
    if interests.contains("Cities & streets") {
      ids.formUnion([
        "building-ven", "building-hend", "building-edu", "building-oslo",
      ])
    }
    if interests.contains("Space & materials") {
      ids.formUnion([
        "building-kimb", "building-sch", "building-fall2", "building-rei",
      ])
    }
    return ids
  }

  // A chosen gallery filter takes precedence over the inferred starting point.
  func startingDiscipline(in scope: Discipline) -> Discipline {
    guard scope == .all else { return scope }
    let buildings = picks.filter { Architecture.photos[$0] != nil }.count
    let interested = interests.contains("Architecture") || !preferredBuildings.isEmpty
    if buildings == 0 && !interested { return .painting }
    if buildings * 3 >= picks.count * 2 { return .architecture }
    return .all
  }
  static let legacyOpening = [
    "435683", "436819", "436535", "437881", "437153", "10481", "klee", "12127", "tanguy",
    "cma-136510",
  ]
  static let vocabulary =
    (try? JSONDecoder().decode(
      [String: [String]].self,
      from: Data(contentsOf: resources.appendingPathComponent("traits.json")))) ?? [:]
  static func traits(_ id: String) -> [String] {
    if let labels = vocabulary[id] { return labels }
    guard let building = Architecture.photos[id]?.0 else { return [] }
    return (Architecture.ideas[building.id] ?? []).sorted().map { $0.lowercased() }
  }
  var emphasis: [String] {
    let labels = picks.flatMap(Self.traits)
    let counts = Dictionary(grouping: labels, by: { $0 }).mapValues { $0.count }
    return counts.keys.sorted { a, b in
      counts[a] == counts[b]
        ? labels.firstIndex(of: a)! < labels.firstIndex(of: b)! : counts[a]! > counts[b]!
    }
  }
  var summary: String {
    if picks.isEmpty {
      if interests.contains("Cities & streets") {
        return "Let’s look at how buildings shape a street."
      }
      if interests.contains("Space & materials") {
        return "Let’s see how light and materials shape a room."
      }
      if interests.contains("Architecture") { return "Let’s read a building from the outside in." }
      return "Let’s start with a few different ways of looking. You can shape your guide as you go."
    }
    guard let words = emphasis.first else {
      return "Let’s follow the connections between your choices."
    }
    return "You seem drawn to " + words + "."
  }
  var topicIDs: [String] {
    let groups = [
      ["437153", "cyclops", "437383", "cma-153374"],
      ["435683", "436545", "437153", "klee", "437383"],
      ["436535", "437854", "436528", "cma-136510", "cma-113945"],
      ["438417", "12127", "435683", "10480", "tanguy"],
      ["435809", "10497", "435728", "437881", "cma-153374"],
      ["12127", "436533", "436535", "437881", "cma-136510"],
    ]
    return zip(Self.topics, groups).filter { interests.contains($0.0) }.flatMap { $0.1 }
  }
}

struct Album: Identifiable, Codable {
  var id = UUID()
  var name: String
  var ids: [String]
}

extension Library {
  nonisolated static let visualMatches: [String: [String]] = {
    guard let bytes = try? Data(contentsOf: resources.appendingPathComponent("affinity.json"))
    else { return [:] }
    return (try? JSONDecoder().decode([String: [String]].self, from: bytes)) ?? [:]
  }()
  var taste: Taste { archive.profile ?? Taste() }
  var guidePreferences: String {
    guard archive.tailorAI == true else { return archive.preferences }
    return [
      archive.preferences, "Experience level: " + taste.level,
      "Interests: " + taste.interests.joined(separator: ", "),
      "Visual interests: " + taste.emphasis.joined(separator: ", "),
      "Previously explored concepts: " + (archive.studied ?? []).joined(separator: ", "),
    ].joined(separator: "\n")
  }
  func resolve(_ id: String) -> Work? { archive.saved.first { $0.id == id } ?? record(id) }
  func connection(_ w: Work, to other: Work) -> (Int, String) {
    let sharedIdeas = w.concepts.intersection(other.concepts).sorted()
    if let idea = sharedIdeas.first, (w.building == nil) != (other.building == nil) {
      return (10 + sharedIdeas.count * 3, idea + " as in " + other.title)
    }
    let otherTraits = Taste.traits(other.id)
    let common = Taste.traits(w.id).filter { otherTraits.contains($0) }
    let shared = common.first
    let subject = Set(w.rawTags.split(separator: "|")).intersection(
      other.rawTags.split(separator: "|")
    ).sorted().first
    let artist = w.artist == other.artist && w.artist != "Unidentified artist"
    let style = w.movement == other.movement && !w.movement.isEmpty
    let rank = Self.visualMatches[other.id]?.firstIndex(of: w.id) ?? 10
    let score =
      (10 - rank) + (common.count * 5) + (subject == nil ? 0 : 2) + (artist ? 8 : 0)
      + (style ? 5 : 0)
    if artist { return (score, "More by " + w.artist) }
    if let shared {
      return (score, shared.prefix(1).uppercased() + shared.dropFirst() + " as in " + other.title)
    }
    if style { return (score, "Another view of " + w.movement) }
    if rank < 10 { return (score, "A visual echo of " + other.title) }
    if let subject { return (score, "A shared subject · " + String(subject)) }
    return (score, "A different perspective")
  }
  func ranked(_ profile: Taste, personal: Bool = true) -> [Work] {
    let chosen = profile.picks.compactMap(record)
    let saved = personal ? Array(archive.saved.prefix(10)) : []
    let recent =
      personal
      ? Array((archive.recent ?? []).prefix(8)).compactMap(resolve) : []
    let topics = Set(profile.topicIDs)
    func best(_ w: Work, _ others: [Work]) -> Int {
      others.map { connection(w, to: $0).0 }.max() ?? 0
    }
    let scores = feature.map { w -> (Work, Int) in
      var score = best(w, chosen) * 3 + best(w, saved) * 2 + best(w, recent)
      if topics.contains(w.id) { score += 25 }
      if personal && recent.contains(where: { $0.id == w.id }) { score -= 35 }
      return (w, score)
    }
    return scores.sorted { $0.1 > $1.1 }.map { $0.0 }
  }
  var revisingProfile: Bool { archive.introduction?.revising ?? (archive.profile != nil) }
  var pausedIntroduction: Bool { archive.introduction?.paused == true }
  var canSkipIntroduction: Bool {
    setupStep == 0 && draft == Taste() && (draftDiscipline ?? discipline) == discipline
  }
  func restoreIntroduction(_ saved: Introduction) {
    let ids = Set((feature + Architecture.introductory).map(\.id))
    var answers = saved.answers
    answers.picks.removeAll { !ids.contains($0) }
    draft = answers
    draftDiscipline = saved.discipline
    // Version 1.2 saved two rounds and put preferences at step 3.
    roundOne = (saved.first ?? Taste.legacyOpening).filter(ids.contains)
    roundTwo = saved.paintings.filter(ids.contains)
    roundThree = (saved.third ?? []).filter(ids.contains)
    roundBasis = saved.basis ?? [:]
    let migrated = saved.first == nil && saved.step >= 3 ? saved.step + 1 : saved.step
    var step = min(5, max(saved.revising ? 1 : 0, migrated))
    if step > 0 && Set(roundOne).count != 10 {
      startRounds()
      step = 1
    }
    if step >= 2 && Set(roundTwo).count != 10 { roundTwo = adaptiveRound(2) }
    if step >= 3 && Set(roundThree).count != 10 { roundThree = adaptiveRound(3) }
    setupStep = step
  }
  func resumeIntroduction() {
    guard let saved = archive.introduction else { return }
    editingTaste = false
    restoreIntroduction(saved)
  }
  func leaveSetup() {
    if revisingProfile {
      setupStep = nil
      draftDiscipline = nil
      archive.introduction = nil
      draft = taste
      roundTwo = []
      roundOne = []
      roundThree = []
      roundBasis = [:]
      write()
    } else if canSkipIntroduction {
      finishSetup(Taste())
    } else {
      finishSetup(draft, pause: true)
    }
  }
  func editProfile() {
    startRounds()
    setupStep = 1
    editingTaste = false
  }
  func nextSetup() {
    guard let step = setupStep, step < 5 else { return }
    switch step {
    case 0: if roundOne.isEmpty { startRounds() }
    case 1: roundTwo = adaptiveRound(2)
    case 2: roundThree = adaptiveRound(3)
    default: break
    }
    setupStep = step + 1
  }
  func finishSetup(_ profile: Taste, start: Bool = false, pause: Bool = false) {
    if let draftDiscipline {
      discipline = draftDiscipline
      archive.discipline = discipline
    }
    if pause || (setupStep == nil && pausedIntroduction) {
      archive.introduction?.answers = profile
      archive.introduction?.paused = true
      archive.introduction?.discipline = nil
      if archive.introduction?.step == 0 { archive.introduction?.step = 1 }
    } else {
      archive.introduction = nil
    }
    archive.profile = profile
    archive.journey = makeJourney(profile)
    write()
    setupStep = nil
    draftDiscipline = nil
    switchSection("For You")
    if start, let journey = startingCourse {
      self.start(journey, at: progress(journey).complete ? 0 : progress(journey).index)
    }
  }
  func rememberQuery() {
    let q = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))
    guard archive.rememberHistory != false, q.count >= 2, archive.searches?.first != q else {
      return
    }
    archive.searches =
      [q]
      + Array(
        (archive.searches ?? []).filter { $0.localizedCaseInsensitiveCompare(q) != .orderedSame }
          .prefix(29))
    write()
  }
  func annotations(_ ids: Set<String>) -> [Work] {
    let selected = archive.saved.filter { ids.contains($0.id) }
    let saved = Set(selected.map(\.id))
    let remaining = ids.subtracting(saved).sorted().compactMap { record($0) ?? siteCover($0) }
    return selected + remaining
  }
  func shelfWorks(conversationOwner: String? = nil) -> [Work] {
    switch shelf {
    case "Bookmarks": return (archive.bookmarks ?? []).compactMap { siteCover($0) ?? resolve($0) }
    case "Recent": return (archive.recent ?? []).compactMap(resolve)
    case "Details": return annotations(Set(archive.spots.keys))
    case "Notes":
      return annotations(
        Set(
          archive.notes.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .keys))
    case "Conversations":
      return annotations(Set(archive.conversations(for: conversationOwner).keys))
    case "Groups":
      return (archive.groups?.first { $0.id == albumID }?.ids ?? []).compactMap(resolve)
    case "Searches": return []
    default: return archive.saved
    }
  }
  func openTile(_ w: Work, _ list: [Work]) {
    let compare = choosing
    open(w, list)
    guard !compare, section == "Collection" else { return }
    if shelf == "Notes" || shelf == "Conversations" {
      panel = true
      ask = shelf == "Conversations"
    }
    if shelf == "Details" { revisit = archive.spots[w.id] }
  }
}
