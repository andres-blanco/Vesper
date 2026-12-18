import SwiftUI

struct DiscoveryItem: Identifiable {
  let work: Work
  let reason: String
  let reference: Work?
  var id: String { work.id }
}

extension Library {
  // Rank once per work so zooming, taking notes and other panel redraws can't reshuffle the list.
  func explorationQueue(for work: Work) -> [Work] {
    let pool = work.building == nil ? feature : buildings
    let recent = archive.rememberHistory == false ? [] : (archive.recent ?? []).prefix(6)
    let skipped = Set(recent.compactMap { resolve($0)?.workID }).union([work.workID])
    let year = CatalogIndex.startYear(work.year)
    let tags = Set(work.rawTags.lowercased().split(separator: "|"))
    var creators: Set<String> = [ArtistDiscovery.fold(work.artist)]
    var ranked = [(work: Work, score: Int)]()
    for candidate in pool where !skipped.contains(candidate.workID) {
      var score = connection(candidate, to: work).0
      // Museum records outside the featured set often have only subjects and dates.
      score += 3 * tags.intersection(candidate.rawTags.lowercased().split(separator: "|")).count
      if let year, let other = CatalogIndex.startYear(candidate.year), abs(year - other) <= 25 {
        score += 2
      }
      if work.building != nil {
        score += 3 * work.concepts.intersection(candidate.concepts).count
      }
      ranked.append((candidate, score))
    }
    // Break ties independently on each visit, then keep each creator's strongest match.
    return ranked.shuffled().sorted { $0.score > $1.score }.compactMap { item in
      creators.insert(ArtistDiscovery.fold(item.work.artist)).inserted ? item.work : nil
    }
  }

  // Use different visual languages even before we have any preferences.
  static let families: [[String]] = [
    ["45434", "37358", "cma-135180", "cma-707624"],
    ["cma-139454", "36005", "cma-90249", "cma-132015", "36457"],
    ["comp7", "moholy"],
    ["447804", "451023", "446265", "446540", "451403"],
    ["cma-535124", "319625", "317618", "cma-145925"],
    ["321291", "cma-138881"],
    ["cma-143278", "delau", "black"],
    ["cma-170835", "cma-153374", "cma-144961", "cma-136335", "cma-137890"],
    ["435683", "437153", "cyclops", "tanguy", "klee"],
    ["437881", "436535", "436819", "435809", "cma-168322", "cma-136510"],
  ]
  func startRounds() {
    roundBasis = [:]
    roundTwo = []
    roundThree = []
    draft.picks.removeAll { record($0) == nil }
    let keep = Array(draft.picks.prefix(10))
    let paintings = Self.families.shuffled().compactMap { family in
      family.contains(where: keep.contains) ? nil : family.randomElement()
    }
    // Sample a home, an interior, a waterfront and a civic building.
    let groups = [
      ["building-sch", "building-fall2", "building-farn"],
      ["building-kimb", "building-rei", "building-kat"],
      ["building-ven", "building-oslo", "building-syd", "building-gug"],
      ["building-tai", "building-hend", "building-edu", "building-baha"],
    ]
    let buildings = groups.compactMap { group -> String? in
      let ids = group.compactMap { Architecture.byID[$0]?.cover.id }
      return ids.contains(where: keep.contains) ? nil : ids.randomElement()
    }
    let needed = max(0, 4 - keep.filter { Architecture.photos[$0] != nil }.count)
    let opening = keep + Array(buildings.prefix(needed)) + paintings
    roundOne = Array(opening.prefix(10)).shuffled()
  }
  func adaptiveRound(_ step: Int) -> [String] {
    let prior = roundOne + (step == 3 ? roundTwo : [])
    let basis = prior + ["|"] + draft.picks.filter(prior.contains)
    let old = step == 2 ? roundTwo : roundThree
    if old.count == 10 && roundBasis[String(step)] == basis { return old }
    roundBasis[String(step)] = basis
    let anchors = draft.picks.filter(prior.contains).compactMap(record)
    let pinned = draft.picks.filter { !prior.contains($0) }
    // Keep earlier picks visible when revising, even after going back a round.
    var output = Array(pinned.prefix(10))
    let blocked = Set(prior + pinned)
    let buildings = anchors.filter { $0.building != nil }.count
    let target = anchors.isEmpty ? 4 : 2 + (4 * buildings + anchors.count / 2) / anchors.count
    let candidates = (feature + Architecture.introductory).filter {
      !blocked.contains($0.id) && $0.proportion < 3
    }
    let styles = Set(anchors.map(\.movement))
    let artists = Set(anchors.map(\.artist))
    var used = Set(output.compactMap(record).map(\.movement))
    let weights = candidates.shuffled().map { w -> (Work, Int) in
      let best = anchors.map { connection(w, to: $0).0 }.max() ?? 0
      let overlap =
        anchors.map {
          max(
            w.concepts.intersection($0.concepts).count,
            Set(Taste.traits(w.id)).intersection(Taste.traits($0.id)).count)
        }.max() ?? 0
      let known =
        styles.contains(w.movement)
        || (w.artist != "Unidentified artist" && artists.contains(w.artist))
      let novelty = (known ? -30 : 0) + (overlap == 1 ? 15 : overlap == 2 ? 6 : 0) - best / 3
      return (w, step == 2 ? best : novelty)
    }
    for n in output.count..<10 {
      let wantBuilding = output.filter { Architecture.photos[$0] != nil }.count < target
      let remaining = weights.filter { !output.contains($0.0.id) }
      let matches = remaining.filter { ($0.0.building != nil) == wantBuilding }
      let eligible = matches.isEmpty ? remaining : matches
      let diverse = eligible.filter { !used.contains($0.0.movement) }
      let pool = diverse.isEmpty ? eligible : diverse
      let sorted = pool.sorted { $0.1 > $1.1 }
      let pick =
        (step == 3 && n >= 7
          ? sorted.last(where: { !styles.contains($0.0.movement) }) : sorted.first) ?? sorted.first
      if let w = pick?.0 {
        output.append(w.id)
        used.insert(w.movement)
      }
    }
    return output.shuffled()
  }

  func discoveryItems(seed: Int, excluding: Set<String> = []) -> [DiscoveryItem] {
    let chosen = taste.picks.compactMap(record).filter(discipline.includes)
    let likes = Array(archive.saved.filter(discipline.includes).prefix(8))
    let familiar = chosen + likes
    let recent = Array((archive.recent ?? []).prefix(6)).compactMap(record).filter(
      discipline.includes)
    let anchors = familiar.isEmpty ? recent : familiar
    let anchorIDs = Set(anchors.map(\.id))
    let styles = Set(anchors.map(\.movement))
    let artists = Set(anchors.map(\.artist).filter { $0 != "Unidentified artist" })
    let saved = Set(archive.saved.map(\.id))
    let known = Set(archive.recent ?? []).union(saved).union(anchorIDs)
    let interests = Set(taste.topicIDs)
    var picks = [DiscoveryItem]()
    var used = excluding.union(anchorIDs)
    var movements = Set<String>()
    var links = Set<String>()
    var pool = feature.filter { !used.contains($0.id) && !saved.contains($0.id) }
    if pool.count < 10 {
      pool = feature.filter { !anchorIDs.contains($0.id) && !excluding.contains($0.id) }
    }
    let scored = pool.enumerated().map { index, w -> (Work, Work?, Int, Int) in
      let nearest = anchors.map { ($0, connection(w, to: $0).0) }.max { $0.1 < $1.1 }
      let score = (nearest?.1 ?? 0) + (interests.contains(w.id) ? 4 : 0)
      let variation = (index * 47 + seed * 31 + index * seed * 7) % 97
      return (w, nearest?.0, score, variation)
    }
    // Five close matches, three connections across styles and two unfamiliar works.
    for index in 0..<10 {
      var best: (DiscoveryItem, Int)?
      for (w, a, score, jitter) in scored where !used.contains(w.id) {
        let novel = !styles.contains(w.movement) && !artists.contains(w.artist)
        let overlap = a.flatMap { other in
          Taste.traits(w.id).first(where: Taste.traits(other.id).contains)
        }
        var value: Int
        var why: String
        if anchors.isEmpty {
          value = jitter + (interests.contains(w.id) ? 30 : 0)
          why = w.movement
        } else if index < 5 {
          value = score * 9 + jitter / 2
          why = a.map { connection(w, to: $0).1 } ?? w.movement
        } else if index < 8 {
          value = (novel ? 140 : 0) + (overlap == nil ? 0 : 120) + jitter - abs(score - 9) * 3
          why =
            overlap.map { $0.prefix(1).uppercased() + $0.dropFirst() + " in " + w.movement }
            ?? w.movement
        } else {
          value = (novel ? 140 : 0) - score * 8 + jitter
          why = "A detour into " + w.movement
        }
        if links.contains(why) { value -= 110 }
        if known.contains(w.id) { value -= 80 }
        if movements.contains(w.movement) { value -= 210 }
        if best == nil || value > best!.1 {
          best = (DiscoveryItem(work: w, reason: why, reference: index < 8 ? a : nil), value)
        }
      }
      if let item = best?.0 {
        links.insert(item.reason)
        picks.append(item)
        used.insert(item.id)
        movements.insert(item.work.movement)
      }
    }
    return picks
  }
}

// Match non-featured records using museum metadata only. No requests to museums
// or to the guide are needed until a result is actually displayed.
func widerSelection(_ works: ArraySlice<Work>, chosen: Pathway?, anchors: [Work]) -> [Work] {
  let routes: [String: [String]] = [
    "Bauhaus": ["abstraction", "abstract", "geometric", "mondrian", "constructivism"],
    "Korea": ["china", "korea"], "India": ["india", "tibet", "nepal"],
    "Iran": ["iran", "persia", "iraq"],
    "Ethiopia": ["ethiopia", "egypt"],
    "Mexico": ["mexico", "american art museum", "brazil", "peru", "argentina", "uruguay"],
    "Symbolism": ["redon", "moreau", "böcklin", "symbolism"],
    "icon": ["icon", "buddha", "mandala", "gospels"],
  ]
  let subjects: Set<String>
  if let chosen {
    subjects = Set(routes[chosen.search] ?? [chosen.search.lowercased()])
  } else {
    let ids = Set(anchors.map(\.id))
    let relevant = Pathway.paths.filter { !ids.isDisjoint(with: $0.ids) }
    subjects = Set(relevant.flatMap { routes[$0.search] ?? [$0.search.lowercased()] })
  }
  let artists = Set(anchors.map(\.artist).filter { !$0.lowercased().contains("unidentified") })
  let avoided = Set(anchors.map(\.id))
  var close = [Work]()
  var related = [Work]()
  var other = [Work]()
  // Sampling from a shuffled copy avoids favoring any provider's ordering.
  for w in works.shuffled() where !avoided.contains(w.id) {
    if chosen == nil && artists.contains(w.artist) {
      close.append(w)
    } else if !subjects.isEmpty {
      let info = (w.rawTags + " " + w.artist + " " + w.title + " " + w.museum).lowercased()
      if subjects.contains(where: info.contains) {
        related.append(w)
      } else if chosen == nil {
        other.append(w)
      }
    } else {
      other.append(w)
    }
    if chosen != nil && related.count >= 20 { break }
    if close.count >= 5 && related.count >= 10 && other.count >= 4 { break }
  }
  if chosen != nil { return Array(related.prefix(4)) }
  let known = Array(close.prefix(2))
  let next = Array(related.prefix(3 - known.count))
  let random = Array(other.prefix(4 - known.count - next.count))
  var results = known + next + random
  results.append(contentsOf: close.dropFirst(known.count).prefix(4 - results.count))
  results.append(contentsOf: related.dropFirst(next.count).prefix(4 - results.count))
  return results
}
