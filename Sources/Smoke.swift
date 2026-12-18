#if DEBUG
  import SwiftUI
  extension Root {
    @MainActor private func checkLegacyCollection() async throws {
      precondition(ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] != nil)
      let art = lib.feature[0]
      let image = Work(row: [
        "local-" + UUID().uuidString, "Old photo", "Personal import", "", "", "",
        "Your collection", "", "", "jpg",
      ])
      let file = gallery.appendingPathComponent(image.id + ".jpg")
      let bytes = try Data(contentsOf: art.cover!)
      try bytes.write(to: file)
      var previous = Archive()
      previous.saved = [image, art]
      previous.recent = [image.id, art.id]
      previous.notes[image.id] = "Keep this note"
      previous.playlists = [
        TVPlaylist(id: UUID(), name: "Mixed", works: [art, image]),
        TVPlaylist(id: UUID(), name: "Personal", works: [image]),
      ]
      try JSONEncoder().encode(previous).write(to: lib.location, options: .atomic)
      let restored = Library()
      assert(restored.archive.saved == [art] && restored.resolve(image.id) == nil)
      assert(restored.archive.playlists?.map(\.works) == [[art]])
      restored.shelf = "Recent"
      assert(restored.shelfWorks() == [art])
      let read = try? await Pictures.shared.bytes(image)
      assert(read == nil)
      restored.write()
      let reopened = Library().archive
      assert(reopened.legacyImports == [image] && reopened.legacyPlaylists?.count == 2)
      assert(reopened.notes[image.id] == "Keep this note")
      assert((try? Data(contentsOf: file)) == bytes)
    }

    func smoke(_ win: NSWindow) {
      Task { @MainActor in
        @MainActor func snap(_ name: String, sheet: Bool = false) async {
          try? await Task.sleep(for: .seconds(1))
          guard let dir = ProcessInfo.processInfo.environment["VESPER_TEST_DIR"],
            let view = (sheet ? win.attachedSheet : win)?.contentView,
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
          else { return }
          view.cacheDisplay(in: view.bounds, to: rep)
          try? rep.representation(using: .png, properties: [:])?.write(
            to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
        func report(_ text: String) {
          print(text)
          fflush(stdout)
        }
        guard ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] != nil else { return }
        report("Featured \(lib.feature.count), searchable \(lib.all.count)")
        assert(lib.all.count > 10000 && Set(lib.all.map(\.id)).count == lib.all.count)
        assert(lib.all.allSatisfy { $0.valid })
        if CommandLine.arguments.contains("--online-test") {
          assert(lib.feature.allSatisfy { $0.cover == nil })
          assert(Architecture.buildings.flatMap(\.works).allSatisfy { $0.cover == nil })
          let credits = ArtworkCredits.curated
          let images = Architecture.buildings.flatMap(\.works).count + PlaceCollection.data.pictures.count
          assert(credits.count == lib.feature.count + images && credits.allSatisfy { $0.source != nil })
          assert(credits.filter { $0.imageCredit != nil }.count == images)
          var checked = Set<String>()
          for work in lib.feature {
            let host = work.originalURL!.host!
            if checked.insert(host).inserted {
              let image = try! await Pictures.shared.thumb(work, size: 200)
              assert(image.width > 0 && image.height > 0)
              report("Fetched featured preview from " + host)
            }
          }
          assert(checked.count == 4)
          report("Download-only build and curated artwork credits passed.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--movement-test") {
          lib.finishSetup(Taste())
          try! await MovementTests.run(lib)
          win.setContentSize(NSSize(width: 1280, height: 850))
          lib.browse(.movements)
          await snap("Movements")
          lib.browse(.movement("Impressionism"))
          if CommandLine.arguments.contains("--movement-live") {
            lib.findMovementWorks()
            await lib.movementTask?.value
            report("Wikimedia: \(lib.movementPage.works.count) new works, failure: \(lib.movementPage.failed)")
            try? await Task.sleep(for: .seconds(4))
          }
          await snap("Impressionism")
          win.setContentSize(NSSize(width: 920, height: 610))
          lib.browse(.movement("De Stijl"))
          await snap("DeStijl")
          report("Movement galleries passed.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--tour-test") {
          let original = win.frame
          win.setContentSize(NSSize(width: 1300, height: 826))
          lib.finishSetup(Taste())
          await snap("Today")
          lib.switchSection("Tours")
          await snap("AllTours")
          lib.changeDiscipline(.painting)
          await snap("PaintingTours")
          win.setContentSize(NSSize(width: 920, height: 610))
          await snap("CompactTours")
          lib.changeDiscipline(.all)
          guide.coursePrompt = "La Boca architecture and painters"
          await snap("PlanTour")
          guide.coursePrompt = ""
          lib.switchSection("For You")
          await snap("CompactHome")
          lib.changeDiscipline(.painting)
          lib.switchSection("Tours")
          lib.start(.dreams, at: 0)
          compare()
          assert(!lib.panel && lib.pair == nil)
          await snap("FirstLook")
          lib.next(1)
          compare()
          assert(lib.active?.id == "klee" && lib.pair?.id == "cyclops")
          await snap("LookBack")
          lib.learn(false)
          assert(lib.panel && !lib.ask)
          await snap("TwoWorks")
          lib.next(1)
          assert(!lib.panel && lib.pair == nil && lib.active?.id == "tanguy")
          lib.close()
          assert(lib.unfinished?.id == Course.dreams.id)
          await snap("Resume")
          win.setContentSize(NSSize(width: 1300, height: 826))
          lib.start(.dreams, at: 2)
          await snap("LastLook")
          lib.learn(false)
          await snap("Read")
          lib.archive.notes["tanguy"] = "The horizon makes those shapes look enormous."
          lib.next(1)
          assert(lib.finishedTour?.id == Course.dreams.id)
          assert(Library().progress(.dreams).complete && lib.active == nil)
          await snap("Recap", sheet: true)
          lib.finishedTour = nil
          win.setFrame(original, display: true)
          report("Looking, comparison, lesson reveal, resume and recap passed")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--mixed-live") {
          let works = try! await guide.tourCandidates("Venice architecture and painters",library:lib,discipline:.all,used:[])
          let art = works.filter { $0.building == nil }
          let sites = works.filter { $0.building != nil }
          report("Venice · \(sites.count) sites · \(art.count) pictures · \(art.filter(\.wikimedia).count) from Commons")
          assert(lib.archive.routes?.first?.id == "Q641")
          assert(!art.isEmpty && !sites.isEmpty)
          if let online = art.first(where: \.wikimedia) {
            let course = try! await SiteTests.save([sites[0],online],lib:lib,guide:guide,prompt:"Venice architecture and painters")
            assert(Library().record(course.lessons[1].workID) == online)
            report("Restored " + online.title + " by " + online.artist)
          }
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--sites-test") {
          try! await SiteTests.run(lib, guide: guide)
          report("Passed architect, place, landmark and saved tour checks")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--sites-live") {
          lib.finishSetup(Taste())
          for name in ["salamone", "la boca", "La Bombonera"] {
            do {
              let works = try await guide.tourCandidates(name, library: lib, discipline: .all, used: [])
              guard let route = lib.archive.routes?.first, route.subject.matches(name),
                !works.isEmpty, works.allSatisfy({ $0.onlineBuilding != nil }) else {
                fatalError("No matching route for " + name)
              }
              report("\(route.subject.name), \(route.subject.detail) — \(works.count) sites, \(works.compactMap(\.building).flatMap(\.views).count) views")
              report(works.prefix(8).map(\.title).joined(separator: " · "))
              lib.showSites(route.subject)
              try? await Task.sleep(for: .seconds(3))
              await snap(name)
              let image = try await Pictures.shared.thumb(works[0], size: 600)
              report("Preview: \(image.width) × \(image.height)")
              let saved = try await SiteTests.save(works, lib: lib, guide: guide)
              let restored = Library()
              assert(restored.routeWorks(route.id).count == works.count)
              restored.start(saved, at: 0)
              assert(restored.active == works.first)
              report("Restored " + saved.title)
            } catch {
              fatalError(name + " error: " + String(describing: error))
            }
          }
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--source-test") {
          lib.finishSetup(Taste())
          try! await SourceTests.run(lib)
          lib.settings = true
          await snap("Sources", sheet: true)
          lib.settings = false
          try? await Task.sleep(for: .milliseconds(500))
          NSApp.terminate(nil)
          return
        }
        if let path = ProcessInfo.processInfo.environment["VESPER_TEST_SOURCE"] {
          lib.finishSetup(Taste())
          lib.switchSection("Explore")
          let file = try! SourceFile.read(URL(fileURLWithPath: path))
          lib.query = file.artist ?? file.name
          assert(lib.sources.files.isEmpty && lib.results().isEmpty)
          try! await lib.updateSources([file])
          let works = lib.results()
          assert(works.count == file.works.count && lib.artistGallery == nil)
          assert(lib.sources.records.values.allSatisfy(\.valid))
          let work = works.dropFirst().first ?? works[0]
          try? await Task.sleep(for: .seconds(4))
          await snap("DirectResults")
          lib.openTile(work, works)
          let image = try! await Pictures.shared.original(work)
          reveal()
          await snap("DirectViewer")
          assert(lens.image?.width == image.width && lib.artistGallery == nil)
          lens.zoom(1.8)
          try? await Task.sleep(for: .milliseconds(500))
          assert(!lens.status.atFit)
          lib.collect(work)
          for _ in 0..<100 where !lib.pending.isEmpty {
            try? await Task.sleep(for: .milliseconds(100))
          }
          assert(lib.has(work) && fm.fileExists(atPath: work.file.path))
          lib.close()
          try! await lib.updateSources([])
          assert(lib.results().isEmpty)
          let restored = Library()
          restored.switchSection("Collection")
          assert(restored.results() == [work])
          restored.openTile(work, restored.results())
          assert(restored.active == work)
          let saved = try! await Pictures().original(work)
          assert(saved.width == image.width && saved.height == image.height)
          report("Opened \(work.title) directly from \(works.count) works. Saved \(work.file.lastPathComponent) and reopened from disk after removing the source.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--artist-live") {
          lib.finishSetup(Taste())
          win.setContentSize(NSSize(width: 1660, height: 960))
          lib.switchSection("Explore")
          lib.query = "Moreau"
          await snap("SearchMoreau")
          lib.byArtist("Gustave Moreau")
          await lib.artistTask?.value
          report("First page: \(lib.results().count), failed: \(String(describing: lib.artistGallery?.failed))")
          try? await Task.sleep(for: .seconds(3))
          await snap("Moreau")
          guard let sample = lib.results().first(where: { $0.wikimedia }) else {
            report("Wikimedia results unavailable. Retained local and museum results.")
            exit(1)
          }
          do { _ = try await Pictures.shared.thumb(sample, size: 500) }
          catch {
            report("Failed to open Commons preview: " + error.localizedDescription)
            exit(1)
          }
          lib.query = "Wikimedia"
          try? await Task.sleep(for: .seconds(3))
          await snap("Commons")
          lib.query = ""
          let count = lib.results().count
          lib.findWorks()
          await lib.artistTask?.value
          report("Second page: \(lib.results().count), failed: \(String(describing: lib.artistGallery?.failed))")
          assert(count > 6 && lib.results().count > count)
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--map-test") {
          lib.finishSetup(Taste())
          lib.discipline = .all
          lib.showWorldMap()
          try? await Task.sleep(for: .seconds(3))
          await snap("World")
          win.setContentSize(NSSize(width: 920, height: 610))
          await snap("CompactWorld")
          lib.showWorldMap(at: Catalog.records["436535"])
          try? await Task.sleep(for: .seconds(2))
          await snap("Origin")
          lib.browse(.all)
          await snap("ExploreMap")
          lib.showWorldMap(at: Architecture.covers.first)
          try? await Task.sleep(for: .seconds(2))
          await snap("Building")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--architecture-test") {
          try! await ArchitectureTests.run(lib)
          lib.switchSection("For You")
          await snap("Crossovers")
          lib.showConnection(Architecture.data.connections[0])
          await snap("Observe")
          lib.connectionRevealed = true
          await snap("Reveal")
          lib.open(Architecture.covers[0], Architecture.covers)
          lib.panel = true
          strip = true
          reveal()
          await snap("Architecture")
          lib.close()
          lib.changeDiscipline(.architecture)
          lib.switchSection("Explore")
          await snap("Buildings")
          if !CommandLine.arguments.contains("--offline-test") {
            lib.open(Architecture.byID["building-farn"]!.cover, Architecture.covers)
            strip = true
            try? await Task.sleep(for: .seconds(4))
            reveal()
            await snap("Farnsworth")
          }
          report("Architecture checks finished.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--image-test") {
          try! await ThumbnailTests.run(jpeg: Data(contentsOf: lib.feature[0].cover!))
          try! await ArtistTests.run()
          try! await GallerySearchTests.run()
          report("Gallery search, cancellation, creator links and sorting passed.")
          await TourSelectionTests.run()
          try! await checkLegacyCollection()
          lib.finishSetup(Taste())
          await ArtistTests.checkProfile(lib)
          await snap("ArtistProfile")
          lib.backToArtists()
          await snap("ArtistSearch")
          report("Artist profiles and browser-only museum records passed.")
          report("Legacy images preserved on disk and excluded from the gallery and slideshows.")
          report("Tour selection, novelty, topic matching and narrow requests passed.")
          report("Artist discovery, filtering, paging, retry, cache and persistence passed.")
          report(
            "40 previews recovered. Request limits, coalescing, cooldown, validation and retry limits passed."
          )
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--keychain-test") {
          lib.finishSetup(Taste())
          for section in ["For You", "Explore", "Tours", "Collection"] {
            lib.switchSection(section)
            try? await Task.sleep(for: .milliseconds(350))
          }
          lib.settings = true
          try? await Task.sleep(for: .milliseconds(500))
          lib.settings = false
          try? await Task.sleep(for: .milliseconds(500))
          lib.open(lib.feature[0], lib.feature)
          lib.learn(true)
          try? await Task.sleep(for: .milliseconds(500))
          await guide.testDeferredSignIn()
          try! await guide.testConversationSwitching(lib, lens: lens)
          report("Account and workspace isolation, request context, drafts, relaunch, forgetting an account and local deletion passed.")
          report(
            "Zero startup or browsing reads. Denial, retry, cached session, relaunch and missing sign-in passed."
          )
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--museum-test") {
          let originalFrame = win.frame
          lib.finishSetup(
            Taste(picks: ["437153", "cma-139454", "comp7"], interests: ["Hidden symbols"]))
          win.setContentSize(NSSize(width: 1521, height: 980))
          for section in ["For You", "Explore", "Tours", "Collection"] {
            lib.switchSection(section)
            await snap(section.replacingOccurrences(of: " ", with: ""))
          }
          lib.jumpToSelection()
          await snap("Selection")
          lib.switchSection("For You")
          await snap("ReturnHome")
          lib.browse(.movement("Bauhaus"))
          await snap("Bauhaus")
          lib.browse(.artists)
          lib.query = "Gustave Moreau"
          await snap("Artists")
          win.setContentSize(NSSize(width: 920, height: 610))
          lib.jumpToSelection()
          await snap("Small")
          lib.switchSection("Explore")
          tv.queue = [lib.feature[0]]
          lib.focusSearch.toggle()
          await snap("Search")
          assert(win.firstResponder is NSTextView, "Search should take keyboard focus")
          tv.queue = []
          lib.switchSection("Tours")
          await snap("SmallTours")
          lib.switchSection("Collection")
          lib.shelf = "Groups"
          lib.albumID = lib.archive.groups?.first?.id
          await snap("SmallGroups")
          lib.switchSection("Explore")
          if !win.styleMask.contains(.fullScreen) { win.toggleFullScreen(nil) }
          try? await Task.sleep(for: .seconds(1.4))
          report("Full screen \(win.styleMask.contains(.fullScreen)) \(win.frame)")
          await snap("Wide")
          if win.styleMask.contains(.fullScreen) { win.toggleFullScreen(nil) }
          try? await Task.sleep(for: .seconds(1.4))
          win.setFrame(originalFrame, display: true)
          NSApp.terminate(nil)
          return
        }
        let prior = lib.archive.saved
        let playlists = lib.archive.playlists?.map(\.name)
        if CommandLine.arguments.contains("--legacy-draft") {
          assert(
            lib.setupStep == 4 && lib.roundOne == Taste.legacyOpening && lib.roundThree.count == 10)
          assert(
            lib.draft.picks == ["437153", "435683"] && lib.draft.interests == ["Hidden symbols"])
          assert(lib.roundTwo[0] == "cyclops")
          let reload = Library()
          assert(reload.setupStep == 4 && reload.roundThree == lib.roundThree)
          report("Version 1.2 preferences migrated in place, including choices and round order")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--mixed-onboarding") {
          let original = win.frame
          win.setContentSize(NSSize(width: 920, height: 610))
          await snap("WelcomeSmall")
          lib.nextSetup()
          lib.draft.picks = lib.roundOne.filter { lib.record($0)?.building != nil }
          await snap("MixedPicks")
          lib.nextSetup()
          lib.nextSetup()
          lib.nextSetup()
          lib.draft.interests = ["Cities & streets", "Space & materials"]
          await snap("GuideSmall")
          lib.nextSetup()
          await snap("ArchitectureStart")
          lib.draft.picks = ["cma-143278", "photo-49902034"]
          await snap("PairSmall")
          win.setContentSize(NSSize(width: 1340, height: 880))
          await snap("Pair")
          try! await OnboardingTests.run(lib)
          win.setFrame(original, display: true)
          report("Mixed onboarding, offline starters, discipline changes and revisions passed.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--prepare-draft") {
          assert(lib.setupStep == 0 && lib.archive.profile == nil)
          lib.nextSetup()
          lib.draft.picks = [lib.roundOne.first { lib.record($0)?.building != nil }!,
                             lib.roundOne.first { lib.record($0)?.featured == true }!]
          let firstRound = Library()
          assert(firstRound.draft == lib.draft && firstRound.setupStep == 1)
          lib.nextSetup()
          lib.draft.picks.append(lib.roundTwo[6])
          assert(lib.problem.isEmpty && lib.roundTwo.count == 10)
          let round = try! JSONEncoder().encode(lib.roundTwo)
          try! round.write(to: home.appendingPathComponent("expected.json"))
          report("Wrote a partial first round and a second-round selection. Quitting mid-step.")
          NSApp.terminate(nil)
          return
        }
        if CommandLine.arguments.contains("--resume-draft") {
          let round = try! JSONDecoder().decode(
            [String].self, from: Data(contentsOf: home.appendingPathComponent("expected.json")))
          assert(lib.setupStep == 2 && lib.roundTwo == round && !lib.revisingProfile)
          assert(lib.draft.picks == [lib.roundOne.first { lib.record($0)?.building != nil }!,
                                     lib.roundOne.first { lib.record($0)?.featured == true }!, round[6]])
          report("Restored exact second round, order and picks across processes")
          let frame = win.frame
          if !win.styleMask.contains(.fullScreen) { win.toggleFullScreen(nil) }
          try? await Task.sleep(for: .seconds(1.4))
          report(
            "Native full screen \(win.styleMask.contains(.fullScreen)) · \(win.contentView!.bounds.size)"
          )
          await snap("RoundRestored")
          lib.nextSetup()
          assert(lib.roundThree.count == 10 && lib.setupStep == 3)
          await snap("NewDirections")
          lib.nextSetup()
          lib.draft.interests = ["Hidden symbols", "Art in history"]
          lib.draft.level = Taste.levels[2]
          let preferences = Library()
          assert(preferences.setupStep == 4 && preferences.draft == lib.draft)
          await snap("InterestsWide")
          lib.nextSetup()
          assert(Library().setupStep == 5)
          await snap("IslandWide")
          lib.draft.picks = ["437153", "435683"]
          await snap("PortraitWide")
          lib.draft.picks = ["435683", "437153"]
          lib.setupStep = 4
          assert(Library().setupStep == 4)
          lib.leaveSetup()
          let paused = Library()
          assert(paused.setupStep == nil && paused.pausedIntroduction && paused.taste == lib.draft)
          await snap("Paused")
          lib.resumeIntroduction()
          assert(lib.setupStep == 4 && lib.draft == paused.taste)
          assert(Library().setupStep == 4 && !lib.revisingProfile)
          lib.nextSetup()
          if win.styleMask.contains(.fullScreen) { win.toggleFullScreen(nil) }
          try? await Task.sleep(for: .seconds(1.2))
          win.setContentSize(NSSize(width: 1608, height: 1099))
          await snap("Island")
          win.setContentSize(NSSize(width: 920, height: 610))
          await snap("IslandSmall")
          lib.draft.picks = ["437153", "435683"]
          await snap("PortraitSmall")
          lib.finishSetup(lib.draft)
          let completed = Library()
          assert(completed.setupStep == nil && completed.archive.introduction == nil)
          let committed = lib.taste
          lib.editProfile()
          lib.draft.picks = []
          assert(Library().draft.picks.isEmpty && Library().taste == committed)
          lib.leaveSetup()
          assert(Library().archive.introduction == nil && Library().taste == committed)
          assert(lib.archive.saved == prior && lib.archive.playlists?.map(\.name) == playlists)
          report(
            "Step changes, interests, level, pause/resume, completion and edit cancellation passed")
          win.setFrame(frame, display: true)
          NSApp.terminate(nil)
          return
        }
        assert((lib.setupStep == 0) == (lib.archive.profile == nil))
        let originalFrame = win.frame
        let small = CommandLine.arguments.contains("--small-test")
        win.setContentSize(
          small ? NSSize(width: 920, height: 610) : NSSize(width: 1300, height: 826))
        lib.setupStep = 0
        lib.draft = Taste()
        await snap("Welcome")
        lib.nextSetup()
        assert(lib.roundOne.count == 10)
        assert(Library.families.filter { !Set($0).isDisjoint(with: lib.roundOne) }.count == 6)
        assert(lib.roundOne.filter { lib.record($0)?.building != nil }.count == 4)
        lib.draft.picks = Array(lib.roundOne.prefix(3))
        await snap("Picks")
        lib.nextSetup()
        assert(lib.roundTwo.count == 10 && Set(lib.roundTwo).isDisjoint(with: lib.roundOne))
        await snap("Second")
        lib.nextSetup()
        assert(Set(lib.roundOne + lib.roundTwo + lib.roundThree).count == 30)
        let third = Library()
        assert(
          third.setupStep == 3 && third.roundThree == lib.roundThree
            && third.roundOne == lib.roundOne)
        await snap("NewDirections")
        lib.nextSetup()
        lib.draft.interests = ["Stories & myths", "Hidden symbols"]
        await snap("Choices")
        lib.nextSetup()
        await snap("Profile")
        lib.finishSetup(lib.draft)
        let initial = Library()
        assert(
          initial.archive.saved == prior && initial.archive.playlists?.map(\.name) == playlists
            && initial.setupStep == nil)
        assert(initial.section == "For You" && initial.taste.picks == lib.draft.picks)
        let tour = initial.archive.journey!
        assert(tour.lessons.count == 8 && Set(tour.lessons.map(\.workID)).count == 8)
        assert(Library.visualMatches.count == lib.feature.count)
        for work in lib.feature {
          let thumb = try! await Pictures.shared.thumb(work, size: 700)
          assert(thumb.width > 0)
        }
        await snap("ForYou")
        let sampleMix = lib.discoveryItems(seed: 0)
        lib.switchSection("Explore")
        assert(lib.results().count == lib.all.count)
        lib.browse(.artists)
        lib.query = "Moreau"
        assert(lib.results().contains { $0.artist == "Gustave Moreau" })
        lib.byArtist("Gustave Moreau")
        assert(
          lib.section == "Explore" && lib.query.isEmpty
            && lib.results().contains { $0.id == "437153" })
        lib.backToArtists()
        assert(lib.scope == .artists && lib.query == "Moreau")
        lib.browse(.movement("Bauhaus"))
        assert(
          lib.results().contains { $0.id == "comp7" }
            && lib.results().contains { $0.id == "moholy" })
        assert(
          CatalogIndex.shared.groups.values.allSatisfy { group in
            !group.isEmpty && Set(group.map(\.id)).count == group.count
          })
        lib.browse(.movement("Ming dynasty"))
        assert(lib.results().contains { !$0.featured })
        lib.browse(.place("Japan"))
        assert(lib.results().contains { $0.id == "45434" })
        lib.browse(.subject("Landscapes"))
        assert(lib.results().count > 100)
        lib.browse(.period("1800–1899"))
        assert(
          lib.results().contains { $0.id == "437153" }
            && !lib.results().contains { $0.id == "comp7" })
        assert(CatalogIndex.startYear("18th century") == 1700)
        assert(CatalogIndex.startYear("dated 1039 AH/1630 CE") == 1630)
        assert(CatalogIndex.startYear("ca. 1290–1224 BCE") == -1290)
        assert(CatalogIndex.startYear("n.d.") == nil)
        lib.jumpToSelection()
        assert(lib.section == "For You" && lib.scope == .all)
        report("Catalog scopes, artist navigation, period dates and For You jump passed")
        assert(sampleMix.count == 10)
        let secondMix = lib.discoveryItems(seed: 1, excluding: Set(sampleMix.map(\.id)))
        assert(
          secondMix.count == 10 && Set(sampleMix.map(\.id)).isDisjoint(with: secondMix.map(\.id)))
        assert(Pathway.paths.allSatisfy { $0.ids.allSatisfy { lib.record($0)?.featured == true } })
        assert(lib.all.count >= 30000 && lib.all.contains { $0.id.hasPrefix("sia-") })
        assert(!guide.busy && !guide.answering && lib.archive.saved == prior)
        lib.jumpToSelection()
        await snap("Selection")
        let wider = widerSelection(
          lib.all.dropFirst(lib.feature.count), chosen: Pathway.paths[2], anchors: [])
        assert(
          wider.count == 4 && Set(wider.map(\.id)).count == 4 && wider.allSatisfy { !$0.featured })
        let fresh = lib.taste
        lib.draft = fresh
        lib.draft.picks = []
        lib.editProfile()
        assert(lib.roundOne.count == 10 && lib.revisingProfile && lib.draft.picks.isEmpty)
        lib.leaveSetup()
        assert(lib.taste == fresh && lib.archive.introduction == nil)
        report("Wider catalog suggestions and non-destructive profile revision passed")
        lib.switchSection("Explore")
        lib.query = "Bauhaus"
        assert(
          lib.results().contains { $0.id == "comp7" }
            && lib.results().contains { $0.id == "moholy" })
        lib.query = ""
        lib.switchSection("For You")
        report(
          "Three unique rounds, preserved order, discovery rotation, all pathways and Bauhaus passed"
        )
        let first = lib.record("437153")!
        lib.closer(first)
        assert(lib.looking && !lib.revealed)
        await snap("Closer")
        lib.revealReading(first)
        assert(lib.revealed && lib.archive.understood?.contains(first.id) == true)
        lib.close()
        lib.start(tour, at: 0)
        lib.next(1)
        lib.close()
        let reopened = Library()
        assert(reopened.unfinished?.id == "seeing" && reopened.progress(tour).index == 1)
        assert(reopened.archive.studied?.contains(tour.lessons[0].heading) == true)
        assert(reopened.guidePreferences == reopened.archive.preferences)
        reopened.archive.tailorAI = true
        assert(reopened.guidePreferences.contains(tour.lessons[0].heading))
        await snap("HomeResume")
        let edited = Taste(
          picks: ["436535", "cma-136510"], interests: ["How it’s painted"], level: "Go deeper")
        let changed = lib.makeJourney(edited)
        assert(changed.lessons.count == 8 && Set(changed.lessons.map(\.workID)).count == 8)
        assert(changed.lessons[0].workID == tour.lessons[0].workID)
        let previousSearches = lib.archive.searches
        lib.archive.rememberHistory = false
        lib.query = "Example private query"
        lib.rememberQuery()
        assert(lib.archive.searches == previousSearches)
        lib.query = ""
        lib.archive.rememberHistory = true
        let spot = CGRect(x: 0.1, y: 0.12, width: 0.3, height: 0.2)
        lib.archive.spots[first.id] = spot
        lib.switchSection("Collection")
        lib.shelf = "Details"
        assert(lib.results().contains(first))
        lib.openTile(first, [first])
        assert(lib.revisit == spot)
        lib.close()
        lib.archive.spots[first.id] = nil
        lib.archive.notes[first.id] = "A note"
        lib.shelf = "Notes"
        assert(lib.results().contains(first))
        lib.archive.notes[first.id] = nil
        lib.archive.append(Exchange(question: "Test", answer: "Test"), to: first.id, owner: "test")
        lib.shelf = "Conversations"
        assert(lib.results().isEmpty && lib.results(conversationOwner: "test").contains(first))
        lib.archive.clearConversation(first.id, owner: "test")
        report(
          "Profile changes, private browsing, bookmarked views, note and conversation shelves passed"
        )
        lib.switchSection("Explore")
        lib.query = "Monet"
        assert(
          lib.results().contains { $0.id.hasPrefix("nga-") }
            && lib.results().contains { $0.id.hasPrefix("cma-") })
        lib.switchSection("Collection")
        lib.shelf = "Searches"
        assert(Library().archive.searches?.first == "Monet")
        await snap("SearchHistory")
        if lib.has(first) {
          let group = Album(name: "Favorites", ids: [first.id])
          lib.archive.groups = [group]
          lib.albumID = group.id
          lib.shelf = "Groups"
          assert(lib.results() == [first])
          await snap("Groups")
        }
        lib.switchSection("Explore")
        report(
          "Guided setup, migration, 80 painting previews, journey resume, opt-in personalization, catalog and history passed"
        )
        if CommandLine.arguments.contains("--guide-test") {
          NSApp.terminate(nil)
          return
        }
        win.setFrame(originalFrame, display: true)
        ZoomTests.run()
        await checkSlideshow(win)
        await snap("Explore")
        let savedQueue = tv.queue
        func tourReply(stops: Int) -> String {
          let route = Course(
            id: "test", title: "Test", introduction: "Intro",
            lessons: Array(Course.dreams.lessons.prefix(stops)), takeaway: "Takeaway")
          return String(decoding: try! JSONEncoder().encode(route), as: UTF8.self)
        }
        let eligible = Set(Course.dreams.lessons.map(\.workID))
        let sample = tourReply(stops: 3)
        let parsed = try! TourResponse.parse(tourReply(stops: 1), prompt: "test", eligible: eligible)
        assert(parsed.lessons.count == 1)
        assert(
          (try? TourResponse.parse(tourReply(stops: 0), prompt: "test", eligible: eligible)) == nil)
        assert(
          (try? TourResponse.parse(
            sample, prompt: "test", eligible: eligible.subtracting(["tanguy"]))) == nil)
        assert(
          (try? TourResponse.parse(
            sample.replacingOccurrences(of: "tanguy", with: "klee"), prompt: "test",
            eligible: eligible)) == nil)
        assert((try? TourResponse.parse("{}", prompt: "test", eligible: eligible)) == nil)
        for tour in Course.starters {
          for stop in tour.lessons {
            let art = lib.record(stop.workID)!
            assert(art.valid)
            let image = try! await Pictures.shared.thumb(art, size: 700)
            assert(image.width > 0)
          }
        }
        lib.switchSection("Tours")
        await snap("Tours")
        lib.start(Course.dreams, at: 1)
        lib.next(1)
        assert(lib.active?.id == "tanguy")
        assert(Library().progress(Course.dreams).index == 2)
        assert(!lib.panel)
        compare()
        assert(lib.pair?.id == "klee" && lib.active?.id == "tanguy")
        lib.learn(false)
        await snap("Lesson")
        lib.close()
        lib.start(Course.history, at: 7)
        lib.next(1)
        assert(lib.progress(Course.history).complete && lib.active == nil)
        assert(lib.finishedTour?.id == Course.history.id)
        lib.finishedTour = nil
        let checked = try! await guide.resolveTour(
          sample, prompt: "Surrealism", candidates: lib.feature, lib: lib)
        assert(checked.lessons.count == 3 && guide.courseStatus.hasPrefix("Checking painting 3 of 3"))
        let restored = Library()
        assert(restored.courses.contains(where: { $0.id == checked.id }))
        lib.archive.courses?.removeAll { $0.id == checked.id }
        lib.write()
        guide.courseStatus = ""
        assert(tv.queue == savedQueue && tv.movie == nil)
        lib.switchSection("Explore")
        report("Tour validation, 11 offline lessons, progress, completion and TV isolation passed")
        guide.checkCallback = true
        guide.login()
        for _ in 0..<50 where guide.busy { try? await Task.sleep(for: .milliseconds(100)) }
        report("Simulated callback: " + guide.status)
        assert(guide.status.contains("declined"))
        guide.checkCallback = false
        guide.status = ""
        lib.query = "Vermeer"
        if !ProcessInfo.processInfo.arguments.contains("--offline-test"),
          let item = lib.results().first(where: { !$0.featured })
        {
          do {
            let im = try await Pictures.shared.thumb(item, size: 600)
            report("Online catalog thumbnail \(im.width) × \(im.height)")
          } catch { report("Online catalog unavailable \(error)") }
        }
        lib.query = "Moreau"
        assert(lib.results().count >= 2)
        lib.query = ""
        let w = lib.feature[2]
        lib.open(w, lib.feature)
        await snap("Painting")
        for _ in 0..<15 where lens.loading { try? await Task.sleep(for: .seconds(1)) }
        report(
          "Image \(lens.pixels), \(lens.error), canvas \(String(describing:lens.canvas?.bounds))")
        ZoomTests.checkActualView(lens)
        await ZoomTests.checkPanning(lens)
        lens.focus(w.points[0])
        lib.panel = true
        reveal()
        await snap("Details")
        report("Zoom \(lens.percent)")
        assert(lens.status.atNative || lens.percent > 100)
        if lens.status.enlargement > 0 {
          // Opening the panel changes the viewport and can restart the asynchronous crop.
          @MainActor func hasDetail() -> Bool {
            lens.canvas?.painting.superlayer?.sublayers?.contains(where: {
              $0.name == "Magnified detail"
            }) == true
          }
          for _ in 0..<80 where !hasDetail() { try? await Task.sleep(for: .milliseconds(50)) }
          assert(hasDetail())
          report("Rendered magnification " + lens.status.label)
        }
        assert(lens.status.atNative == (lens.canvas?.zoom == lens.canvas?.scale.nativeZoom))
        if let image = lens.image {
          let jpg = jpeg(image)
          assert(jpg?.hasPrefix("data:image/jpeg;base64,") == true)
        }
        lib.ask = true
        await snap("Guide")
        lib.panel = false
        if !ProcessInfo.processInfo.arguments.contains("--offline-test") {
          lib.pair = lib.feature[3]
        }
        lens.fit()
        await snap("Compare")
        if !ProcessInfo.processInfo.arguments.contains("--offline-test") { lib.next(1) }
        assert(lib.active?.id != lib.pair?.id)
        lib.close()
        lib.browse(.artists)
        await snap("Artists")
        lib.switchSection("Collection")
        if !ProcessInfo.processInfo.arguments.contains("--offline-test") {
          if !lib.has(w) { lib.collect(w) }
          for _ in 0..<15 where !lib.pending.isEmpty { try? await Task.sleep(for: .seconds(1)) }
          if lib.has(w) {
            let reread = Library()
            assert(reread.has(w))
            report("Saved and reloaded \(w.file.lastPathComponent)")
          } else {
            report("Save error \(lib.problem)")
          }
        }
        if ProcessInfo.processInfo.arguments.contains("--offline-test") {
          assert(lib.has(w) && !lens.pixels.isEmpty)
          report("Offline read passed")
        }
        await snap("Collection")
        report("Finished")
        NSApp.terminate(nil)
      }
    }
  }
#endif
