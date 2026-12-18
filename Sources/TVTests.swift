#if DEBUG
  import AVKit
  import SwiftUI

  extension Root {
    @MainActor func checkSlideshow(_ win: NSWindow) async {
      guard let folder = ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] else { return }
      let dir = URL(fileURLWithPath: folder)
      func snapshot(_ name: String) {
        guard let view = win.attachedSheet?.contentView,
          let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
        else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(
          to: dir.appendingPathComponent(name + ".png"))
      }
      assert(!tv.player.allowsExternalPlayback)
      tv.queue = []
      tv.toggle(lib.feature[2])
      tv.add([lib.feature[2], lib.feature[1]])
      assert(tv.queue.count == 2)
      tv.title = "Sunday gallery"
      tv.interval = 5
      tv.save(lib)
      assert(Library().archive.playlists?.first?.works == tv.queue)
      tv.presented = true
      try? await Task.sleep(for: .seconds(1))
      snapshot("TVSetup")
      for four in [false, true] {
        tv.uhd = four
        tv.prepare()
        for _ in 0..<600 where tv.progress != nil { try? await Task.sleep(for: .milliseconds(100)) }
        guard let movie = tv.movie else { fatalError("No slideshow: \(tv.problem)") }
        let url = movie.url
        let data = try! Data(contentsOf: url)
        try! data.write(to: dir.appendingPathComponent(four ? "4k.mp4" : "hd.mp4"))
        let asset = AVURLAsset(url: url)
        let duration = try! await asset.load(.duration)
        assert(abs(duration.seconds - 10) < 0.01)
        for _ in 0..<100 where tv.player.currentItem?.status != .readyToPlay {
          try? await Task.sleep(for: .milliseconds(100))
        }
        assert(tv.player.currentItem?.status == .readyToPlay)
        tv.playPause()
        try? await Task.sleep(for: .milliseconds(800))
        assert(tv.player.currentTime().seconds > 0)
        tv.step(1)
        try? await Task.sleep(for: .milliseconds(500))
        assert(tv.index == 1)
        tv.playPause()
        try? await Task.sleep(for: .milliseconds(200))
        assert(!tv.playing)
        snapshot(four ? "TV4K" : "TVHD")
        if !four {
          tv.repeats = true
          _ = await tv.player.seek(
            to: CMTime(seconds: 9.7, preferredTimescale: 600), toleranceBefore: .zero,
            toleranceAfter: .zero)
          tv.player.play()
          for _ in 0..<40 {
            try? await Task.sleep(for: .milliseconds(100))
            if tv.index == 0, tv.playing, (0.15..<4).contains(tv.player.currentTime().seconds) {
              break
            }
          }
          print("Loop position", tv.index, tv.playing, tv.player.currentTime().seconds)
          fflush(stdout)
          assert(
            tv.index == 0 && tv.playing && (0.15..<4).contains(tv.player.currentTime().seconds))
          print("Slideshow loop passed")
        }
        tv.stop()
        assert(!fm.fileExists(atPath: url.path))
        print("Slideshow \(four ? "4K":"HD") passed • \(data.count) bytes")
        fflush(stdout)
      }
      tv.presented = false
      try? await Task.sleep(for: .milliseconds(400))
    }
  }
#endif
