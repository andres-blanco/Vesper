import AVKit
import SwiftUI

struct TVPlaylist: Codable, Identifiable {
  let id: UUID
  var name: String
  var works: [Work]
}

@MainActor final class TVSession: NSObject, ObservableObject {
  @Published var presented = false
  @Published var selecting = false
  @Published var queue: [Work] = []
  @Published var title = ""
  @Published var interval = 30
  @Published var uhd = false
  @Published var repeats = true { didSet { player.actionAtItemEnd = repeats ? .none : .pause } }
  @Published var progress: Int?
  @Published var movie: TVMovie?
  @Published var problem = ""
  @Published var playing = false
  @Published var external = false
  @Published var index = 0
  @Published var cinema: NSWindow?
  let player = AVPlayer()
  private var timeObserver: Any?
  private var job: Task<Void, Never>?
  private var ticket = UUID()
  private var observations = [NSKeyValueObservation]()
  private var itemObservation: NSKeyValueObservation?
  private var finished = false
  private var priorSelection: [Work] = []
  private var priorTitle = ""
  var editing: Bool { progress == nil && movie == nil }
  var current: Work? {
    guard let movie, movie.works.indices.contains(index) else { return nil }
    return movie.works[index]
  }

  override init() {
    super.init()
    player.allowsExternalPlayback = true
    #if DEBUG
      if ProcessInfo.processInfo.environment["VESPER_TEST_DIR"] != nil {
        player.allowsExternalPlayback = false
      }
    #endif
    player.actionAtItemEnd = .none
    observations.append(
      player.observe(\.isExternalPlaybackActive, options: [.initial, .new]) { [weak self] p, _ in
        Task { @MainActor in self?.external = p.isExternalPlaybackActive }
      })
    observations.append(
      player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
        Task { @MainActor in self?.playing = p.timeControlStatus != .paused }
      })
    NotificationCenter.default.addObserver(
      self, selector: #selector(endReached(_:)), name: .AVPlayerItemDidPlayToEndTime, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(failure(_:)), name: .AVPlayerItemFailedToPlayToEndTime, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(shutdown), name: NSApplication.willTerminateNotification,
      object: nil)
  }
  @objc func shutdown() { stop() }
  func open(_ lib: Library, conversationOwner: String?) {
    if selecting {
      finishSelection()
      return
    }
    if editing && queue.isEmpty {
      if lib.section == "Tours"
        || (lib.section == "Collection" && lib.active == nil && lib.query.isEmpty
          && lib.shelf == "Saved")
      {
        queue = lib.archive.saved
      } else if let w = lib.active, !lib.choosing {
        queue = [w]
      } else if lib.scope != .movements && (lib.section == "Collection" || !lib.query.isEmpty
        || (lib.scope != .all && lib.scope != .artists))
      {
        queue = Array(lib.results(conversationOwner: conversationOwner).prefix(lib.filterLimit))
      } else {
        queue = lib.archive.saved
      }
    }
    presented = true
  }
  func beginSelection(_ lib: Library) {
    guard editing else { return }
    priorTitle = title
    priorSelection = queue
    lib.close()
    if ["For You", "Tours"].contains(lib.section) || lib.scope == .artists || lib.scope == .movements {
      lib.switchSection("Explore")
    }
    selecting = true
    presented = false
  }
  func finishSelection(cancel: Bool = false) {
    if cancel {
      queue = priorSelection
      title = priorTitle
    }
    selecting = false
    priorSelection = []
    presented = true
  }
  func contains(_ work: Work) -> Bool { queue.contains { $0.id == work.id } }
  func toggle(_ work: Work) {
    guard editing else { return }
    if contains(work) { queue.removeAll { $0.id == work.id } } else { queue.append(work) }
  }
  func add(_ works: [Work]) {
    guard editing else { return }
    var ids = Set(queue.map(\.id))
    queue.append(contentsOf: works.filter { ids.insert($0.id).inserted })
  }
  func save(_ lib: Library) {
    let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, !queue.isEmpty else { return }
    var lists = lib.archive.playlists ?? []
    if let i = lists.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
      lists[i].works = queue
    } else {
      lists.append(TVPlaylist(id: UUID(), name: name, works: queue))
    }
    lib.archive.playlists = lists
    lib.write()
  }
  func prepare() {
    guard editing, !queue.isEmpty else { return }
    let items = queue
    let seconds = interval
    let quality = uhd
    let id = UUID()
    problem = ""
    ticket = id
    progress = 0
    job = Task {
      do {
        let file = try await TVMovie.render(items, interval: seconds, uhd: quality) {
          [weak self] done in
          if self?.ticket == id { self?.progress = done }
        }
        guard ticket == id, !Task.isCancelled else {
          try? fm.removeItem(at: file.url)
          return
        }
        install(file)
      } catch {
        guard ticket == id else { return }
        progress = nil
        if !Task.isCancelled { problem = error.localizedDescription }
      }
    }
  }
  private func install(_ file: TVMovie) {
    movie = file
    progress = nil
    index = 0
    finished = false
    let item = AVPlayerItem(url: file.url)
    itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
      Task { @MainActor in
        if item.status == .failed && self?.player.currentItem === item {
          self?.problem =
            item.error?.localizedDescription ?? "The slideshow could not play. Stop and try HD."
        }
      }
    }
    player.replaceCurrentItem(with: item)
    timeObserver = player.addPeriodicTimeObserver(
      forInterval: CMTime(value: 1, timescale: 3), queue: .main
    ) { [weak self] time in
      Task { @MainActor in
        guard let self, let movie = self.movie, time.seconds.isFinite else { return }
        let next = min(movie.works.count - 1, max(0, Int(time.seconds) / movie.interval))
        if next != self.index { self.index = next }
      }
    }
  }
  func playPause() {
    if playing { player.pause() } else if finished { jump(0, resume: true) } else { player.play() }
  }
  func jump(_ i: Int, resume: Bool? = nil) {
    guard let movie, movie.works.indices.contains(i) else { return }
    index = i
    finished = false
    let t = CMTime(value: Int64(movie.interval * i), timescale: 1)
    if resume == true {
      let original = player.currentItem
      player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] ok in
        Task { @MainActor in
          guard let self, ok, self.player.currentItem === original else { return }
          self.player.play()
        }
      }
    } else {
      player.seek(to: t, toleranceBefore: .zero, toleranceAfter: .zero)
    }
  }
  func step(_ direction: Int) {
    guard let movie else { return }
    let n = movie.works.count
    jump((index + n + direction) % n)
  }
  @objc private func endReached(_ note: Notification) {
    guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
    if repeats { jump(0, resume: true) } else { finished = true }
  }
  @objc private func failure(_ note: Notification) {
    guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
    problem = "Playback stopped unexpectedly. Check the AirPlay receiver or try HD."
  }
  func stop() {
    ticket = UUID()
    job?.cancel()
    job = nil
    progress = nil
    cinema?.close()
    cinema = nil
    if let obs = timeObserver {
      player.removeTimeObserver(obs)
      timeObserver = nil
    }
    itemObservation = nil
    player.pause()
    player.replaceCurrentItem(with: nil)
    if let movie { try? fm.removeItem(at: movie.url) }
    movie = nil
    index = 0
    playing = false
    finished = false
    problem = ""
  }
  func showWindow() {
    guard movie != nil else { return }
    if let cinema {
      cinema.makeKeyAndOrderFront(nil)
      return
    }
    let w = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 960, height: 540),
      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
    )
    w.title = "Vesper — Slideshow"
    w.isReleasedWhenClosed = false
    w.collectionBehavior = [.fullScreenPrimary]
    w.backgroundColor = .black
    w.center()
    w.delegate = self
    cinema = w
    w.contentView = VideoSurface(player: player)
    w.makeKeyAndOrderFront(nil)
  }
}
extension TVSession: NSWindowDelegate {
  func windowWillClose(_ notification: Notification) {
    if let window = notification.object as? NSWindow, window === cinema {
      (window.contentView as? VideoSurface)?.video.player = nil
      cinema = nil
    }
  }
}

final class VideoSurface: NSView {
  let video = AVPlayerLayer()
  init(player: AVPlayer) {
    super.init(frame: .zero)
    wantsLayer = true
    video.player = player
    video.videoGravity = .resizeAspect
    video.backgroundColor = NSColor.black.cgColor
    layer = video
  }
  required init?(coder: NSCoder) { fatalError() }
}
struct MovieScreen: NSViewRepresentable {
  let player: AVPlayer
  func makeNSView(context: Context) -> VideoSurface { VideoSurface(player: player) }
  func updateNSView(_ v: VideoSurface, context: Context) {}
  static func dismantleNSView(_ v: VideoSurface, coordinator: ()) { v.video.player = nil }
}
struct AirPlayPicker: NSViewRepresentable {
  let player: AVPlayer
  func makeNSView(context: Context) -> AVRoutePickerView {
    let view = AVRoutePickerView(frame: .zero)
    view.player = player
    view.isRoutePickerButtonBordered = false
    view.setRoutePickerButtonColor(.white, for: .normal)
    view.setRoutePickerButtonColor(.systemYellow, for: .active)
    view.toolTip = "Choose an AirPlay TV"
    return view
  }
  func updateNSView(_ v: AVRoutePickerView, context: Context) { v.player = player }
}
