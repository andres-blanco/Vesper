import SwiftUI

struct TVPanel: View {
  @EnvironmentObject var guide: Guide
  @EnvironmentObject var lib: Library
  @EnvironmentObject var tv: TVSession
  @State private var credits = false
  @State private var saved = ""
  @State private var deletion: TVPlaylist?
  var lists: [TVPlaylist] { lib.archive.playlists ?? [] }
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        Image(systemName: "airplayvideo").font(.title2).foregroundStyle(gold)
        Text("AirPlay").font(serif(26))
        Spacer()
        Button("Credits…") { credits = true }.disabled(tv.queue.isEmpty && tv.movie == nil)
          .sheet(isPresented: $credits) { ArtworkCredits(works: tv.movie?.works ?? tv.queue) }
        if tv.movie != nil { Button("Stop slideshow") { tv.stop() } }
        Tool("xmark", "Close controls") { tv.presented = false }
      }.padding(.horizontal, 21).frame(height: 64)
      Divider()
      HStack(spacing: 0) {
        queue.frame(width: 315).background(surface)
        Divider()
        VStack(alignment: .leading, spacing: 14) {
          if tv.movie != nil { player } else { setup }
          if !tv.problem.isEmpty {
            Text(tv.problem).foregroundStyle(gold).font(.callout).lineLimit(3)
          }
        }.padding(23).frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }.frame(width: 800, height: 586).foregroundStyle(paper).background(ink).tint(gold)
      .preferredColorScheme(.dark)
      .alert(
        "Delete saved slideshow?",
        isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }),
        presenting: deletion
      ) { show in
        Button("Delete", role: .destructive) {
          lib.archive.playlists?.removeAll { $0.id == show.id }
          lib.write()
        }
        Button("Cancel", role: .cancel) {}
      } message: { show in
        Text("Your images will stay in the gallery.")
      }
  }

  var queue: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Kicker("Queue · \(tv.queue.count)")
        Spacer()
        if tv.editing {
          Menu {
            Button("Choose images…") { tv.beginSelection(lib) }
            if let w = lib.active, lib.course == nil {
              Button("Add current image") { tv.add([w]) }
            }
            Button("Add collection (\(lib.archive.saved.count))") { tv.add(lib.archive.saved) }
              .disabled(lib.archive.saved.isEmpty)
            if lib.section != "Tours" {
              Button("Add current gallery results") {
                tv.add(Array(lib.results(conversationOwner: guide.conversationOwner).prefix(lib.filterLimit)))
              }
            }
            Divider()
            Button("Shuffle order") { tv.queue.shuffle() }.disabled(tv.queue.count < 2)
            Button("Clear queue") {
              tv.queue = []
              tv.title = ""
            }
          } label: {
            Label("Add", systemImage: "plus")
          }.fixedSize()
        }
      }.padding(.horizontal, 16).padding(.top, 16)
      if tv.queue.isEmpty {
        Spacer()
        VStack(spacing: 12) {
          Image(systemName: "rectangle.stack").font(.largeTitle).foregroundStyle(soft)
          Text("Choose what to show").font(serif(19))
          Text("Pick images from any gallery or load a saved slideshow.").foregroundStyle(soft)
            .multilineTextAlignment(.center)
        }.padding(20)
        Spacer()
      } else {
        ScrollViewReader { proxy in
          ScrollView {
            LazyVStack(spacing: 2) {
              ForEach(Array(tv.queue.enumerated()), id: \.element.id) { i, w in
                HStack(spacing: 8) {
                  Artwork(w: w, fill: false).frame(width: 48, height: 48).clipShape(
                    RoundedRectangle(cornerRadius: 4))
                  VStack(alignment: .leading, spacing: 4) {
                    Text(w.title).lineLimit(2).font(.system(size: 13, weight: .medium))
                    Text(w.photo?.label ?? w.artist).font(.caption).lineLimit(1).foregroundStyle(soft)
                  }
                  Spacer(minLength: 0)
                  if tv.editing {
                    VStack(spacing: 5) {
                      Button {
                        tv.queue.swapAt(i, i - 1)
                      } label: {
                        Image(systemName: "chevron.up").frame(width: 18, height: 13)
                      }.disabled(i == 0).help("Move up")
                      Button {
                        tv.queue.swapAt(i, i + 1)
                      } label: {
                        Image(systemName: "chevron.down").frame(width: 18, height: 13)
                      }.disabled(i == tv.queue.count - 1).help("Move down")
                    }.font(.caption).buttonStyle(.plain)
                    Button {
                      tv.toggle(w)
                    } label: {
                      Image(systemName: "xmark.circle").foregroundStyle(soft)
                    }.buttonStyle(.plain).help("Remove from queue")
                  } else if tv.movie != nil && i == tv.index {
                    Image(systemName: "waveform").foregroundStyle(gold)
                  }
                }.padding(8).contentShape(Rectangle()).background(
                  tv.movie != nil && i == tv.index ? dim : Color.clear,
                  in: RoundedRectangle(cornerRadius: 8)
                )
                .onTapGesture { if tv.movie != nil { tv.jump(i) } }.id(i)
              }
            }.padding(.horizontal, 8)
          }.onChange(of: tv.index) { _, i in proxy.scrollTo(i, anchor: .center) }
        }
      }
      if tv.editing {
        Pill(label: "Choose images", icon: "checkmark.circle") { tv.beginSelection(lib) }.frame(
          maxWidth: .infinity
        ).padding(.bottom, 16)
      }
    }.frame(maxHeight: .infinity)
  }
  var setup: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack {
        Kicker("Slideshow")
        Spacer()
        Menu("Saved shows") {
          ForEach(lists) { show in
            Button(show.name) {
              tv.queue = show.works
              tv.title = show.name
              saved = ""
              tv.problem = ""
            }
          }
          Divider()
          Menu("Delete") { ForEach(lists) { show in Button(show.name) { deletion = show } } }
        }.menuStyle(.borderlessButton).disabled(lists.isEmpty || !tv.editing).fixedSize()
      }
      HStack {
        TextField("Name this slideshow", text: $tv.title).textFieldStyle(.roundedBorder)
        let overwrite = lists.contains {
          $0.name.caseInsensitiveCompare(tv.title.trimmingCharacters(in: .whitespacesAndNewlines))
            == .orderedSame
        }
        Button(overwrite ? "Update" : "Save") {
          tv.save(lib)
          saved = "Saved"
        }.disabled(
          tv.queue.isEmpty || tv.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if !saved.isEmpty { Image(systemName: "checkmark").foregroundStyle(gold) }
      }.disabled(!tv.editing).onChange(of: tv.queue) { _, _ in saved = "" }.onChange(of: tv.title) {
        _, _ in saved = ""
      }
      ZStack {
        Color.black
        if let w = tv.queue.first {
          Artwork(w: w, size: 900, fill: false)
        } else {
          Image(systemName: "tv").font(.system(size: 42)).foregroundStyle(soft)
        }
      }.frame(height: 167).clipShape(RoundedRectangle(cornerRadius: 8))
      HStack {
        Picker("Per image", selection: $tv.interval) {
          ForEach([5, 10, 15, 30, 60, 120, 300], id: \.self) { s in
            Text(s < 60 ? "\(s) sec" : "\(s/60) min").tag(s)
          }
        }.fixedSize()
        Spacer()
        Picker("Video", selection: $tv.uhd) {
          Text("HD").tag(false)
          Text("4K").tag(true)
        }.labelsHidden().pickerStyle(.segmented).frame(width: 106)
        Toggle("Loop", isOn: $tv.repeats)
      }.disabled(!tv.editing)
      if let n = tv.progress {
        ProgressView(
          "Preparing \(n) of \(tv.queue.count)", value: Double(n),
          total: Double(max(1, tv.queue.count)))
        Button("Cancel") { tv.stop() }
      } else {
        Text(
          "Prepare a temporary \(tv.uhd ? "4K HEVC":"1080p HD") video, then pick your TV. Only the images appear on the TV."
        ).foregroundStyle(soft).font(.callout).lineSpacing(3)
        Pill(label: "Prepare slideshow", icon: "play.fill", primary: true) { tv.prepare() }
          .disabled(tv.queue.isEmpty)
      }
    }
  }
  var player: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Kicker(tv.external ? "AirPlay active" : "Ready to play")
        Spacer()
        Toggle("Loop", isOn: $tv.repeats)
      }
      ZStack {
        Color.black
        if tv.cinema == nil { MovieScreen(player: tv.player) }
        if let work = tv.current { Artwork(w: work, size: 900, fill: false) }
      }.aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 9))
      HStack {
        Text("\(tv.index+1) / \(tv.queue.count)").foregroundStyle(soft).monospacedDigit()
        Spacer()
        Tool("backward.end.fill", "Previous image") { tv.step(-1) }
        Tool(tv.playing ? "pause.fill" : "play.fill", tv.playing ? "Pause" : "Play") {
          tv.playPause()
        }.background(dim, in: Circle())
        Tool("forward.end.fill", "Next image") { tv.step(1) }
        Spacer()
        AirPlayPicker(player: tv.player).frame(width: 51, height: 38).background(
          gold.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
      }
      Text(
        tv.external
          ? "Use the queue to jump to a image. Close this panel to keep browsing."
          : "Click the AirPlay icon above, select your TV, then press Play. Or press Play to preview here."
      ).foregroundStyle(soft).lineSpacing(3)
      if let photo = tv.current?.imageCredit { PhotoCredit(photo: photo) }
      if let movie = tv.movie, movie.previewCount > 0 {
        Text("Using smaller previews for \(movie.previewCount) of \(movie.works.count) images.")
          .foregroundStyle(gold)
      }
      if !tv.external {
        Button(tv.cinema == nil ? "Open separate video window" : "Show video window") {
          tv.showWindow()
        }
        Text("TV missing? Share the video window from Control Center → Screen Mirroring.").font(
          .caption
        ).foregroundStyle(soft)
      }
    }
  }
}

struct SelectionBar: View {
  @EnvironmentObject var tv: TVSession
  var list: [Work]
  var body: some View {
    HStack {
      Label("\(tv.queue.count) selected for AirPlay", systemImage: "airplayvideo").font(.headline)
      Spacer()
      Button("Add all shown") { tv.add(list) }
      Button("Clear") { tv.queue = [] }
      Button("Cancel") { tv.finishSelection(cancel: true) }
      Button("Done") { tv.finishSelection() }.buttonStyle(.borderedProminent).tint(gold)
        .foregroundStyle(ink)
    }.padding(.horizontal, 32).padding(.vertical, 12).background(gold.opacity(0.12))
  }
}
