import SwiftUI

@main struct Vesper: App {
  @NSApplicationDelegateAdaptor(Delegate.self) var app
  @StateObject var lib = Library()
  @StateObject var tv = TVSession()
  @StateObject var guide = Guide()
  var body: some Scene {
    Window("Vesper", id: "gallery") {
      Root().environmentObject(tv).environmentObject(lib).environmentObject(guide)
        .preferredColorScheme(.dark).tint(gold)
    }.windowStyle(.hiddenTitleBar).defaultSize(width: 1340, height: 880)
      .commands {
        CommandGroup(replacing: .appInfo) {
          Button("About Vesper") { lib.about = true }
        }
        CommandGroup(replacing: .newItem) {
          Button("Search Gallery") {
            lib.close()
            if lib.scope != .world { lib.switchSection("Explore") }
            lib.focusSearch.toggle()
          }.disabled(lib.setupStep != nil).keyboardShortcut("k")
        }
        CommandGroup(replacing: .appSettings) {
          Button("Settings…") { lib.settings = true }.keyboardShortcut(",")
        }
        CommandMenu("Work") {
          Button("AirPlay Slideshow…") { tv.open(lib, conversationOwner: guide.conversationOwner) }.disabled(lib.setupStep != nil)
            .keyboardShortcut(
              "p", modifiers: [.command, .shift])
          Button("About This Work") { lib.learn(false) }.disabled(lib.active == nil)
          Button("Ask the Guide") { lib.learn(true) }.disabled(lib.active == nil)
          Button("Toggle Collection") { if let w = lib.active { lib.collect(w) } }.disabled(
            lib.active == nil)
          Button("Art Tours") {
            lib.close()
            lib.switchSection("Tours")
          }.disabled(lib.setupStep != nil || tv.selecting).keyboardShortcut("3")
          Button("View Collection") {
            lib.close()
            lib.switchSection("Collection")
          }.disabled(lib.setupStep != nil).keyboardShortcut("2")
          Button(lib.discipline == .architecture ? "For You • Architecture" : "For You • Follow Your Eye") {
            lib.close()
            lib.jumpToSelection()
          }.disabled(lib.setupStep != nil || tv.selecting).keyboardShortcut("4")
          Button("For You") {
            lib.close()
            lib.switchSection("For You")
          }.disabled(lib.setupStep != nil || tv.selecting).keyboardShortcut("0")
          Button("Explore") {
            lib.close()
            lib.switchSection("Explore")
          }.disabled(lib.setupStep != nil).keyboardShortcut("1")
        }
      }
  }
}
final class Delegate: NSObject, NSApplicationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
  }
}
struct WindowHook: NSViewRepresentable {
  let ready: (NSWindow) -> Void
  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    DispatchQueue.main.async { if let w = view.window { ready(w) } }
    return view
  }
  func updateNSView(_ nsView: NSView, context: Context) {}
}
struct Root: View {
  @EnvironmentObject var tv: TVSession
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  @StateObject var lens = Lens()
  @StateObject var other = Lens()
  @State var strip = false
  @State var window: NSWindow?
  @State var monitor: Any?
  @State var visible = true
  @State var timer: Task<Void, Never>?
  @State var hovering = false
  @AppStorage("background") var bg = 0
  var immersive: Bool { lib.active != nil && !lib.choosing }
  var body: some View {
    ZStack {
      if lib.setupStep != nil {
        Welcome()
      } else {
        GalleryView(conversationOwner: guide.conversationOwner)
          .opacity(immersive ? 0 : 1).allowsHitTesting(!immersive).accessibilityHidden(immersive)
      }
      if let w = lib.active, !lib.choosing { viewer(w).transition(.opacity) }
      if !lib.notice.isEmpty {
        Text(lib.notice).padding(.vertical, 11).padding(.horizontal, 18).background(
          .black.opacity(0.87), in: Capsule()
        ).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 92).allowsHitTesting(
          false)
      }
    }.frame(minWidth: 920, minHeight: 610).foregroundStyle(paper).background(ink)
      .background(WindowHook(ready: setup)).ignoresSafeArea()
      .sheet(isPresented: $tv.presented) { TVPanel() }
      .sheet(isPresented: $lib.editingTaste) { TasteSheet() }
      .sheet(item: $lib.grouping) { w in GroupSheet(w: w) }
      .sheet(isPresented: $lib.about) { AboutVesper() }
      .sheet(item: $lib.finishedTour) { tour in TourRecap(tour: tour) }
      .sheet(isPresented: $lib.settings) { SettingsView() }
      .alert(
        "Vesper",
        isPresented: Binding(get: { !lib.problem.isEmpty }, set: { if !$0 { lib.problem = "" } })
      ) {
        Button("OK") { lib.problem = "" }
      } message: {
        Text(lib.problem)
      }
      .alert("Use your ChatGPT plan", isPresented: $guide.welcome) {
        Button("Continue") {}
        Button("Manage usage") { NSWorkspace.shared.open(usageURL) }
      } message: {
        Text(
          "Eligible questions draw from your ChatGPT plan or available credits. You can review and limit usage in ChatGPT settings."
        )
      }
      .alert(
        "Remove from your collection?",
        isPresented: Binding(get: { lib.removing != nil }, set: { if !$0 { lib.removing = nil } }),
        presenting: lib.removing
      ) { w in
        Button("Move to Trash", role: .destructive) { lib.remove(w) }
        Button("Cancel", role: .cancel) {}
      } message: { w in
        Text(
          "The saved copy of “\(w.title)” will go to the Trash. Your notes will stay in Vesper."
        )
      }
      .onChange(of: guide.conversationOwner) { old, new in
        if old != nil, old != new, lib.section == "Collection", lib.shelf == "Conversations" {
          lib.viewing = lib.active.map { [$0] } ?? []
        }
      }
      .onChange(of: immersive) { _, on in
        chrome(on)
        if on {
          window?.makeFirstResponder(nil)
          reveal()
        }
      }
      .onChange(of: lib.active?.id) { previousID, _ in
        if previousID != nil { guide.draft = "" }
        reveal()
      }
      .onChange(of: lens.loading) { _, loading in
        if !loading, let rect = lib.revisit, lens.image != nil,
          lens.canvas?.work?.id == lib.active?.id
        {
          lens.canvas?.focus(rect)
          lib.revisit = nil
        }
      }
      .onChange(of: lib.course.map { lib.progress($0).index }) { _, _ in strip = false }
      .onChange(of: lib.panel) { _, _ in reveal() }
      .onDisappear {
        if let monitor { NSEvent.removeMonitor(monitor) }
        timer?.cancel()
      }
  }
  func chrome(_ hide: Bool) {
    for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
      window?.standardWindowButton(b)?.isHidden = hide
    }
  }
  func setup(_ w: NSWindow) {
    guard monitor == nil else { return }
    window = w
    w.titlebarAppearsTransparent = true
    w.isMovableByWindowBackground = false
    w.backgroundColor = .black
    w.acceptsMouseMovedEvents = true
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .mouseMoved]) { e in
      guard e.window === w, w.attachedSheet == nil else { return e }
      if e.type == .mouseMoved {
        if immersive { reveal() }
        return e
      }
      if e.modifierFlags.intersection([.command, .control, .option]).isEmpty {
        if w.firstResponder is NSTextView {
          if e.keyCode == 53 {
            w.makeFirstResponder(nil)
            return nil
          }
          return e
        }
        if e.keyCode == 53, tv.selecting {
          tv.finishSelection(cancel: true)
          return nil
        }
        if e.keyCode == 53, lib.choosing {
          lib.choosing = false
          return nil
        }
        if immersive, key(e) { return nil }
      }
      return e
    }
    #if DEBUG
      if CommandLine.arguments.contains("--smoke") {
        smoke(w)
        return
      }
    #endif
    verifyConnection()
  }
  func key(_ e: NSEvent) -> Bool {
    reveal()
    switch e.keyCode {
    case 53:
      if lens.selecting || lens.region != nil {
        lens.pick()
      } else if lib.panel {
        lib.panel = false
      } else if lib.pair != nil {
        lib.pair = nil
      } else {
        lib.close()
      }
    case 125, 126:
      guard lib.viewCount(lib.active) > 1 || lib.viewCount(lib.pair) > 1 else { return false }
      lib.changeView(
        e.keyCode == 125 ? 1 : -1,
        right: lib.viewCount(lib.active) < 2 || e.modifierFlags.contains(.shift))
    case 48:
      if lib.viewCount(lib.active) > 1 || lib.viewCount(lib.pair) > 1 {
        strip.toggle()
      } else {
        return false
      }
    case 123: lib.next(-1)
    case 124: lib.next(1)
    case 49:
      if lib.conversation != nil { lib.connectionRevealed.toggle() } else { lib.learn(false) }
    default:
      switch e.charactersIgnoringModifiers?.lowercased() {
      case "l": lib.learn(true)
      case "c": compare()
      case "g": window?.toggleFullScreen(nil)
      case "f": if let w = lib.active { lib.collect(w) }
      case "=", "+": lens.zoom(1.45)
      case "-": lens.zoom(1 / 1.45)
      case "0": lens.fit()
      case "1": lens.nativeSize()
      default: return false
      }
    }
    return true
  }
  func reveal() {
    if !visible { visible = true }
    timer?.cancel()
    timer = Task {
      try? await Task.sleep(for: .seconds(2.4))
      guard !Task.isCancelled, !hovering else { return }
      withAnimation(.easeOut(duration: 0.28)) { visible = false }
    }
  }
  func compare() {
    if lib.course != nil {
      lib.comparePreviousStop()
      return
    }
    if lib.pair != nil {
      lib.pair = nil
    } else {
      lib.choosing = true
      lib.panel = false
      lib.switchSection("Explore")
    }
  }
  func viewer(_ w: Work) -> some View {
    VStack(spacing: 0) {
      viewerBody(w)
      if let tour = lib.course, !lib.panel {
        LookingBar(tour: tour)
      } else if let link = lib.conversation, let right = lib.pair {
        ConversationFooter(link: link, left: w, right: right)
      }
    }.onDisappear { strip = false }
  }
  func viewerBody(_ w: Work) -> some View {
    HStack(spacing: 0) {
      ZStack {
        [Color.black, ink, Color(white: 0.91)][max(0, min(2, bg))]
        HStack(spacing: 1) {
          canvas(w, lens, true)
          if let pair = lib.pair {
            Divider()
            canvas(pair, other, false)
          }
        }
        if visible || lens.selecting {
          VStack(spacing: 0) {
            HStack {
              Button {
                lib.close()
              } label: {
                Label(lib.section, systemImage: "chevron.left").font(
                  .system(size: 14, weight: .medium)
                ).padding(.horizontal, 17).frame(height: 40).background(
                  .black.opacity(0.66), in: Capsule())
              }.buttonStyle(.plain)
              Spacer()
              HStack(spacing: 10) {
                if lib.course == nil && lib.conversation == nil {
                  Tool("airplayvideo", "AirPlay slideshow", tv.movie != nil) { tv.open(lib, conversationOwner: guide.conversationOwner) }
                }
                let primaryCount = lib.viewCount(w)
                let viewCount = primaryCount > 1 ? primaryCount : lib.viewCount(lib.pair)
                if viewCount > 1 {
                  Button {
                    strip.toggle()
                  } label: {
                    Label("\(viewCount) views", systemImage: "rectangle.stack")
                      .foregroundStyle(strip ? gold : paper).padding(.horizontal, 9)
                  }.buttonStyle(.plain).help("Browse views (Tab) · ↑ ↓")
                }
                BookmarkButton(w: w)
                SaveButton(w: w)
                if lib.course == nil {
                  Tool("rectangle.split.2x1", "Compare (C)", lib.pair != nil) { compare() }
                }
                Divider().frame(height: 16)
                Tool(
                  lib.course == nil ? "info.circle" : "book",
                  lib.course == nil ? "About (Space)" : "Lesson (Space)", lib.panel && !lib.ask
                ) { lib.learn(false) }
                Tool("sparkles", "Ask the guide (L)", lib.panel && lib.ask) { lib.learn(true) }
                Tool("arrow.up.left.and.arrow.down.right", "Toggle full screen (G)") {
                  window?.toggleFullScreen(nil)
                }
              }.padding(4).background(.black.opacity(0.66), in: Capsule())
            }.onHover {
              hovering = $0
              reveal()
            }
            Spacer()
            if lens.selecting {
              Text("Drag across the detail you want to ask about").padding(12).background(
                .black.opacity(0.73), in: Capsule()
              ).padding(10)
            }
            if strip {
              HStack {
                ViewStrip(w: w)
                if let right = lib.pair { ViewStrip(w: right, right: true) }
              }.padding(.bottom, 8).onHover {
                hovering = $0
                reveal()
              }
            }
            HStack(spacing: 10) {
              if lib.conversation == nil && lib.course == nil {
                VStack(alignment: .leading, spacing: 5) {
                  Text(w.title).font(serif(21)).lineLimit(1)
                  HStack(spacing: 0) {
                    if let photo = w.photo { Text(photo.label) }
                    else { ArtistName(name: w.artist, color: paper.opacity(0.78)) }
                    if !w.year.isEmpty { Text("   " + w.year) }
                  }.foregroundStyle(paper.opacity(0.78)).lineLimit(1)
                }.padding(.horizontal, 15).padding(.vertical, 10).background(
                  .black.opacity(0.63), in: RoundedRectangle(cornerRadius: 13))
              }
              Spacer()
              HStack(spacing: 5) {
                Tool("minus", "Zoom out") { lens.zoom(0.7) }.disabled(lens.status.atFit)
                Button(lens.status.label) { lens.fit() }
                  .buttonStyle(.plain).monospacedDigit()
                  .foregroundStyle(lens.status.enlargement > 0 ? gold : paper)
                  .frame(minWidth: 57)
                  .help(
                    lens.status.enlargement > 0
                      ? "Magnified beyond native resolution · 1 for native size · Click to fit"
                      : "1 for native resolution · Click to fit (0)")
                Tool("plus", "Zoom in") { lens.zoom(1.45) }.disabled(lens.status.atLimit)
                Divider().frame(height: 16)
                Tool(
                  lens.region == nil ? "viewfinder" : "xmark", "Select a detail (Shift-drag)",
                  lens.selecting
                ) { lens.pick() }
              }.padding(4).background(.black.opacity(0.66), in: Capsule())
              if lib.viewing.count > 1 && (lib.course == nil || lib.ask && lib.panel) {
                HStack(spacing: 8) {
                  Tool("chevron.left", "Previous") { lib.next(-1) }
                  Tool("chevron.right", "Next") { lib.next(1) }
                }.padding(4).background(.black.opacity(0.66), in: Capsule())
              }
            }.onHover {
              hovering = $0
              reveal()
            }
          }.padding(20).transition(.opacity)
        }
      }
      if lib.panel { SidePanel(lens: lens, w: w).id(w.id) }
    }
  }
  func canvas(_ w: Work, _ l: Lens, _ main: Bool) -> some View {
    CanvasHost(
      w: w, lens: l, next: { d in if main { lib.next(d) } },
      detail: {
        if main {
          lib.ask = true
          lib.panel = true
        } else {
          l.pick()
          lib.message("Select a detail on the left image")
        }
      }, click: { visible.toggle() }
    )
    .overlay(alignment: lib.course == nil ? .top : .bottomLeading) {
      VStack(alignment: lib.course == nil ? .center : .leading, spacing: 5) {
        if !main && visible && lib.course != nil {
          Text("Previous stop").foregroundStyle(paper).padding(8)
            .background(.black.opacity(0.72), in: Capsule()).allowsHitTesting(false)
        } else if !main && visible && lib.conversation == nil {
          VStack(spacing: 5) {
            Button(w.title + " · " + w.artist) {
              lib.open(w, w.building == nil ? [w] : lib.buildings)
              lib.panel = true
            }.buttonStyle(.plain).lineLimit(1)
            if let photo = w.imageCredit { PhotoCredit(photo: photo) }
          }.padding(9).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 10))
        }
        if l.loading {
          ProgressView().controlSize(.small).padding(7).background(
            .black.opacity(0.55), in: Circle())
        }
        if !l.error.isEmpty && visible {
          Button(l.error + " · Retry") { l.canvas?.load(w) }.padding(6).background(
            .black.opacity(0.8), in: Capsule())
        }
      }.padding(.top, lib.course == nil ? 74 : 0)
        .padding(.leading, lib.course == nil ? 0 : 16)
        .padding(.bottom, lib.course == nil ? 0 : main ? 22 : 76)
        .opacity(lib.course != nil && strip && visible ? 0 : 1)
    }
  }
}
