#if DEBUG
  import Foundation

  @MainActor enum OnboardingTests {
    static func run(_ lib: Library) async throws {
      precondition(ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] != nil)
      let buildings = Architecture.introductory
      assert(buildings.count == 14 && Set(buildings.map(\.workID)).count == buildings.count)
      for work in buildings
        + (Course.architecture.lessons + Course.connections.lessons).compactMap({
          lib.record($0.workID)
        })
      {
        let thumb = try await Pictures.shared.thumb(work, size: 500)
        assert(thumb.width > 0 && work.cover != nil)
      }

      func buildingCount(_ ids: [String]) -> Int {
        ids.filter { lib.record($0)?.building != nil }.count
      }
      assert(buildingCount(lib.roundOne) == 4)
      assert(buildingCount(lib.roundTwo) == 6 && buildingCount(lib.roundThree) == 4)
      assert(Set(lib.roundOne + lib.roundTwo + lib.roundThree).count == 30)
      assert(lib.draftCourse.id == Course.connections.id)
      let restored = Library()
      assert(restored.setupStep == 5 && restored.draft == lib.draft)
      assert(
        restored.roundOne == lib.roundOne && restored.roundTwo == lib.roundTwo
          && restored.roundThree == lib.roundThree)
      restored.leaveSetup()
      let paused = Library()
      assert(paused.pausedIntroduction && paused.startingCourse?.id == Course.connections.id)
      paused.changeDiscipline(.architecture)
      paused.resumeIntroduction()
      assert(paused.draftCourse.id == Course.architecture.id)
      paused.finishSetup(paused.draft, start: true)
      assert(paused.active?.building != nil && paused.course?.id == Course.architecture.id)
      paused.next(1)
      paused.close()

      let finished = Library()
      assert(
        finished.unfinished?.id == Course.architecture.id
          && finished.progress(.architecture).index == 1)
      assert(finished.archive.introduction == nil && finished.discipline == .architecture)
      finished.jumpToSelection()
      assert(finished.homeAnchor == .buildings)
      finished.draft = finished.taste
      finished.editProfile()
      assert(Set(finished.draft.picks).isSubset(of: finished.roundOne))
      finished.draftDiscipline = .painting
      assert(finished.draftCourse.id == "seeing" && Library().draftDiscipline == .painting)
      finished.leaveSetup()
      assert(Library().discipline == .architecture && Library().taste == lib.draft)

      finished.changeDiscipline(.all)
      let first = buildings[0]
      finished.finishSetup(Taste(picks: [first.id]))
      assert(finished.startingCourse?.id == Course.architecture.id)
      assert(
        finished.connections.first?.building == first.workID && !finished.taste.emphasis.isEmpty)
      finished.finishSetup(Taste(interests: ["Architecture"]))
      assert(finished.startingCourse?.id == Course.architecture.id)
      finished.finishSetup(lib.draft, start: true)
      assert(
        finished.course?.id == Course.connections.id
          && finished.visibleCourses.contains { $0.id == Course.connections.id })
      finished.close()
      finished.draft = Taste()
      finished.editProfile()
      finished.draft.picks = finished.roundOne.filter { finished.record($0)?.featured == true }
      finished.nextSetup()
      let second = finished.roundTwo
      assert(buildingCount(second) == 2)
      finished.setupStep = 1
      finished.nextSetup()
      assert(finished.roundTwo == second)
      finished.nextSetup()
      assert(buildingCount(finished.roundThree) == 2)
      finished.draftDiscipline = .painting
      finished.finishSetup(finished.draft, start: true)
      assert(finished.course?.id == "seeing" && Library().discipline == .painting)
      assert(
        finished.archive.journey!.lessons.allSatisfy {
          finished.record($0.workID)?.featured == true
        })
      assert(finished.progress(.architecture).index == 1)
      finished.archive.tourProgress?[Course.architecture.id] = TourProgress(index: 99)
      assert(finished.progress(.architecture).index == 0)
    }
  }
#endif
