import AVFoundation
import SwiftUI

let styles = [
  "Academic art": "Trace a figure’s outline, then study the changes in light inside it. How does the artist build a sense of solid form?",
  "Aestheticism": "Look for a color that returns in small, surprising places. What connects the echoes across the surface?",
  "American Barbizon": "Compare the dark mass of the trees with the light beyond them. How far can you see into the woods?",
  "American Impressionism": "Look at the patches of color in a sunlit surface. How many different colors stand in for white?",
  "American West": "These scenes show how visiting artists pictured the American West. Compare their choices with the stories told by Cheyenne artists in Plains ledger art.",
  "Architectural drawing": "Find a line that gives you a sense of scale. Where would a person fit inside the design?",
  "Ashcan School": "Look for a person or gesture caught in passing. Which bit of the scene seems about to change?",
  "Barbizon school": "Watch how a stand of trees breaks up the sky. What does the light tell you about the time of day?",
  "Botanical illustration": "Find a repeated form within one plant. How does the artist distinguish the different stages of its growth?",
  "Carriage design": "Compare the height of the wheels, the length of the body and the position of the passengers. What kind of ride does each design suggest?",
  "Cleveland School": "Compare the handling of paint in these works associated with Cleveland. Where does the surface reveal how the brush moved?",
  "Costumbrismo": "In Francisco Fierro’s watercolors of Peruvian daily life, follow the details of a garment or a tool. How do they suggest an occupation?",
  "Deccan painting": "Follow the touches of gold and strong color through a scene. Where do they draw your attention first?",
  "Dutch Golden Age": "Look for a surface that catches the light. How few marks does the painter need to suggest glass, cloth or metal?",
  "Early American portraiture": "Look at hands, clothes and objects before you study the face. How does the sitter want to be seen?",
  "Early Netherlandish painting": "Start with the smallest object in the distance. Does the painter give it as much attention as the figures nearby?",
  "East Asian calligraphy": "Follow the brush through a turn. Look for the point where the ink begins to run dry.",
  "Etching revival": "Follow the spaces between the lines. Where does a patch of shadow break into individual strokes?",
  "Georgian portraiture": "Compare the direction of the sitter’s gaze with the turn of the shoulders. What kind of encounter does that create?",
  "Gothic painting": "Look for repeated arches, folds and gestures. How do they carry your eye from one scene to the next?",
  "Himalayan manuscripts": "Look at the narrow space available to the painter on a manuscript leaf. How does a figure fit into that space?",
  "Hudson River School": "Find the smallest figure or building in the landscape. How does it change your sense of distance?",
  "Icon painting": "Study the gestures of the hands. Compare the way a gesture changes across these devotional images.",
  "Jain manuscripts": "Look for the boundaries between an illustration and the surrounding script. How does your eye move between them?",
  "Kalighat painting": "Follow the outline of a figure. Where does a single sweeping stroke take the place of several details?",
  "Les Nabis": "Look for a figure whose outline almost disappears into a patterned surface. Which shape brings it back into view?",
  "Life drawing": "Find the line that carries the weight of the pose. Look for a lighter mark where the artist tried a different position.",
  "Mandalas": "Compare the paths from the edges toward the center. Which repeated shapes help you find your bearings?",
  "Mannerism": "Follow the turn of a body or the reach of an arm. Where does an unexpected proportion change the mood?",
  "Meiji art": "Compare how the artists frame a scene. What details of everyday life appear close to the edges?",
  "Naïve art": "Follow a shift in scale or perspective. What does the artist give the most space to?",
  "Neo-Impressionism": "Move close enough to see the separate touches of color, then pull back. Which colors look different from a distance?",
  "Neoclassicism": "Trace the profile of a face or the edge of a garment. How does the outline hold the figure in place?",
  "Orientalism": "These works reflect outsiders’ views of places and people. What details suggest observation, and which might have been staged for an audience?",
  "Ornamental design": "Find a small unit that repeats. Watch how the designer turns it around a corner or fits it inside a border.",
  "Plains ledger art": "Look at the placement of people and horses on the page. How do the Cheyenne artists show the sequence of an event?",
  "Portrait miniatures": "Check the dimensions and imagine holding the image in your hand. Which details would be visible at that size?",
  "Precisionism": "Trace an edge between light and shadow. Does it describe an object or divide the picture into geometric shapes?",
  "Rajasthani painting": "Notice the spaces between areas of saturated color. How do the figures move across them?",
  "Rococo": "Follow a curve through fabric, foliage or clouds. Where does it reverse direction?",
  "Roman fresco": "Imagine the painted surface as part of a room. Where might the wall seem to open onto another space?",
  "School of Paris": "Compare the ways these artists working in Paris shaped a face. Which details can you leave out and still recognize a person?",
  "Tonalism": "Pick out the lightest and darkest passages. How much of the picture falls between those two tones?",
  "Travel sketching": "Look for the first few lines that establish a place. Which details did the artist leave unfinished?",
  "Trompe-l’œil": "Find the shadow under a piece of paper or an object. What makes it look as though you could reach in and pick it up?",
  "Vedute": "These city views reward a slow walk with your eyes. Follow a street or waterway from the foreground into the distance.",
  "Venetian school": "Look at the transition between two colors. Where does a change in light give a shape its edge?",
  "Viennese modernism": "Compare the marks used for a face with those used for the clothes or the surrounding space. Where does the line feel most alive?",
  "Yuan dynasty": "Look for a change in the pressure of the brush. How does a single mark relate to the larger pattern of the image?",
  "Cubism": "Find an edge that belongs to two different shapes. Does it make you see the same thing from two angles?",
  "Futurism": "Look for a gesture that repeats across the picture. Where does a body end and the motion around it begin?",
  "Orphism": "Follow a curve from one patch of color into the next. Which colors make the circle seem to turn?",
  "Abstraction": "Let your eye follow a shape without naming it. Notice which colors bring it forward and which push it back.",
  "Constructive art": "Read the grid one compartment at a time. Which signs seem to belong together?",
  "American modernism": "Look for a familiar object on the verge of becoming an abstract shape. How does cropping change what you recognize?",
  "Expressionism": "Find the sharpest turn in a contour. What feeling would disappear if you straightened it?",
  "Rinpa": "Look at the gaps between repeated motifs. What changes as your eye travels along the surface?",
  "Edo painting": "Look for a shift from a precise line to an open stretch of paper or silk. How does it set the pace of the scene?",
  "Qing painting": "Follow a single stroke, then step back. Where do individual marks gather into a larger form?",
  "Goryeo painting": "Look for fine lines inside the contours of the figures. How do they change the weight of a garment?",
  "Joseon painting": "Compare the most carefully described detail with the emptiest part of the picture. Where does your gaze settle?",
  "Persian drawing": "Trace a single line. Watch where pressure changes its width and where it nearly disappears.",
  "Persian painting": "Look for a boundary between a figure and a pattern. Which one catches your eye first?",
  "Ethiopian illumination": "Look at the balance between image and writing. How does the painted border change the way you read the page?",
  "Manuscript painting": "Imagine holding the page in your hands. Which details would reward looking from just a few inches away?",
  "Islamic illumination": "Start with a small repeated shape. Follow it across a border until it turns a corner.",
  "Islamic calligraphy": "Follow the spacing of the script. How do tall strokes and long curves set the rhythm of a line?",
  "Nepalese mandala": "Follow a path from the outside of the painting to its center. How often does the pattern change?",
  "Tibetan painting": "Compare the scale of figures near the center and at the edges. What does their placement ask you to notice?",
  "Roman Egypt": "Look for a detail that makes a face feel present. Try covering the highlights in the eyes.",
  "Egyptian facsimile": "These painted copies record details of ancient surfaces. Look for gaps where the artist chose to show damage.",
  "Teotihuacan": "Imagine the edge of this fragment continuing across a wall. Which marks suggest a larger pattern?",
  "Byzantine icon": "Follow the direction of the gazes. Which figure seems to address you directly?",
  "Cretan icon": "Start with the hands. Follow each gesture to see how it connects one figure to another.",
  "Organic architecture": "Trace the point where the building meets its site. Which lines seem to carry the landscape indoors?",
  "Sukiya": "Look at the space between the interior and the garden. Where would you say the room ends?",
  "High-tech architecture": "Look for the parts that support the building. Which of them also shape its silhouette?",
  "Deconstructivism": "Pick two edges that seem to pull in different directions. What holds the composition together?",
  "Contemporary": "Imagine approaching the building on foot. Where does its outline first suggest a way inside?",
  "Bauhaus":
    "The Bauhaus brought artists, designers and craftspeople into one school. Kandinsky taught there. Try reading a line as a force with its own direction, and a color as something that changes the weight of a shape.",
  "Constructivism":
    "Artists working in this tradition built compositions from basic shapes and materials. Moholy-Nagy made this painting before he joined the Bauhaus.",
  "De Stijl":
    "The Dutch De Stijl movement sought a shared visual language across painting and design. Look for the relationship between the colored planes and the empty intervals.",
  "Ukiyo-e":
    "Ukiyo-e artists worked in painting and print. Look at the places where a flat area of color meets a fine contour.",
  "Suprematism":
    "Malevich used geometric shapes to explore the feeling of space. Imagine rotating the picture and see how the apparent pull of gravity changes.",
  "Persian miniature":
    "In Persian manuscript and album painting a small area can hold a whole story. Look for changes in scale and for the relationship between a scene and its border.",
  "Ethiopian icon painting":
    "These Christian images were made for devotion. Look at the repeated gestures and the way the figures address the viewer.",
  "Chaekgeori":
    "Korean screen paintings known as chaekgeori present books and treasured objects. Watch for changes in the angle from which you seem to see each shelf.",
  "Muromachi ink painting":
    "Ink ranges from dense black to a wash so pale it nearly disappears. A passage of untouched ground can read as either water or mist.",
  "Mughal painting":
    "Mughal painters worked on manuscripts and albums in South Asia. In these works the gestures and clothing of a small figure can reward the closest attention.",
  "Impressionism":
    "Many Impressionists explored how a scene changes with the light. Look for separate touches of color that merge as you step back.",
  "Southern Song":
    "This era in Chinese history began in 1127. A handscroll invites you to reveal the landscape section by section, moving from right to left.",
  "Ming dynasty":
    "The Ming dynasty lasted from 1368 to 1644. Here a painter looks back to an earlier poet, bringing literature and landscape together.",
  "Pahari painting":
    "Pahari painting grew in the hill courts of northern India. Look at the use of bright areas of color to separate spaces and groups of figures.",
  "Surrealism":
    "Surrealists explored dreams, unconscious associations and chance. Compare the familiarity of the light with the strangeness of the objects.",
  "Modernism":
    "Modernism includes many experiments with the form of a picture. Ask which rules of conventional space the artist chose to keep.",
  "Symbolism":
    "Symbolists used visible things to suggest invisible experiences, from dreams to fear. Try naming a feeling first, then finding the colors or forms that gave you that feeling.",
  "Romanticism":
    "Romantic artists often explored intense feeling through encounters with nature, history and the imagination. Look at how the scale of a figure changes your sense of the world around it.",
  "Post-Impressionism":
    "This broad label brings together artists who developed very different approaches after Impressionism. Look for color, shape or brushwork that carries an idea beyond what the eye would see.",
  "Realism":
    "Realism gave ordinary subjects and observed details a prominent place in nineteenth-century art. Ask what a painter chose to leave unidealized.",
  "Baroque":
    "Seventeenth-century European artists used light and the arrangement of space to guide attention. Try following the brightest patch to the next brightest.",
  "Northern Renaissance":
    "Artists in northern Europe often built complex stories out of precise details. Compare the foreground figures with the tiny scenes in the distance.",
  "Renaissance":
    "In Renaissance Italy, perspective, classical models and the close study of human gestures helped artists give familiar stories a sense of physical presence.",
  "Vienna Secession":
    "Founded in 1897, the Vienna Secession brought artists and designers together. Look for passages where a three-dimensional scene turns into decorative pattern.",
  "Folk art":
    "Folk art includes work rooted in community traditions and practical crafts. Look at lettering, borders and repeated forms as part of the picture.",
]
struct AccountView: View {
  @EnvironmentObject var guide: Guide
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if guide.signingOut {
        ProgressView("Signing out…").controlSize(.small)
      } else if guide.hasSignIn {
        HStack {
          Text(guide.accountLabel).lineLimit(1)
            .truncationMode(.middle)
          Spacer()
          Button("Sign out") { guide.logout() }.disabled(guide.busy || guide.answering)
        }
        if !guide.needsRestore {
          Menu("Sign out and switch…") {
            ForEach(guide.accounts, id: \.0) { id, name in
              if id != guide.activeClient {
                Button(name) { guide.logout(.switchTo(id)) }
              }
            }
            Button("Add another account or workspace") { guide.logout(.switchTo(nil)) }
          }.disabled(guide.busy || guide.answering)
        }
        if guide.models.isEmpty {
          Button(guide.needsRestore ? "Show account and model" : "Load models") {
            guide.showAccount()
          }
          .disabled(guide.busy || guide.answering)
        } else {
          Picker("Model", selection: Binding(get: { guide.model }, set: guide.select)) {
            ForEach(guide.models, id: \.self) { Text($0).tag($0) }
          }.disabled(guide.busy || guide.answering)
        }
        HStack {
          Text("Using ChatGPT plan").foregroundStyle(soft)
          Spacer()
          Link("Manage usage", destination: usageURL)
        }.font(.caption)
      } else {
        Text("Connect your ChatGPT plan").font(serif(23))
        Text(
          "Eligible requests use your shared ChatGPT and Codex allowance or credits. Your plan must support app access."
        ).foregroundStyle(soft).lineSpacing(3)
        if guide.busy {
          HStack {
            ProgressView().controlSize(.small)
            Button("Cancel") { guide.cancel() }
          }
        } else {
          if guide.accounts.count <= 1 {
            Button {
              guide.login(guide.accounts.first?.0)
            } label: {
              Text("Continue with ChatGPT").font(.system(size: 14, weight: .semibold)).frame(
                maxWidth: .infinity
              ).frame(height: 42).background(.white, in: Capsule()).foregroundStyle(.black)
            }.buttonStyle(.plain)
          }
          if !guide.accounts.isEmpty {
            Menu("Choose account") {
              ForEach(guide.accounts, id: \.0) { id, name in Button(name) { guide.login(id) } }
              Button("Add another account or workspace") { guide.login() }
            }
          }
        }
        Link("Manage usage", destination: usageURL)
      }
      if !guide.status.isEmpty {
        Text(guide.status).font(.callout).foregroundStyle(gold).textSelection(.enabled)
      }
    }
  }
}
struct SettingsView: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  @AppStorage("background") var bg = 0
  @Environment(\.dismiss) var dismiss
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack {
          Text("Vesper").font(serif(31))
          Spacer()
          Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        Picker("Canvas", selection: $bg) {
          Text("Black").tag(0)
          Text("Charcoal").tag(1)
          Text("Gallery white").tag(2)
        }.pickerStyle(.segmented)
        Divider()
        if lib.setupStep == nil && lib.active == nil {
          Button("My taste and history") {
            dismiss()
            lib.draft = lib.taste
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { lib.editingTaste = true }
          }
          Divider()
        }
        SourceSettings()
        Divider()
        Kicker("Personal guide")
        AccountView()
        Text(
          "Guide conversations are separate for each ChatGPT account and workspace. Your collection, tours and learning preferences are shared on this Mac. When you ask, OpenAI receives the artwork record, a reduced image, the visible detail, up to three prior exchanges from this account and the preferences below. Notes stay on your Mac."
        ).font(.callout).foregroundStyle(soft).lineSpacing(3)
        TextField(
          "Learning preferences, e.g. Explain technique in Spanish", text: $lib.archive.preferences,
          axis: .vertical
        ).lineLimit(2...4).textFieldStyle(.roundedBorder).onChange(of: lib.archive.preferences) {
          _, _ in lib.write()
        }
        Divider()
        PrivacyControls()
        Divider()
        Kicker("Shortcuts")
        Text(
          "⌘K  Search       F  Collect       ← →  Browse\nSpace  About       L  Ask       C  Compare       G  Full screen\n+ / −  Zoom       0  Fit       1  Native       Shift-drag  Select       Esc  Back"
        ).lineSpacing(7)
        HStack {
          Button("Show collection folder") { NSWorkspace.shared.open(gallery) }
          Spacer()
          Link(
            "Open access at The Met",
            destination: URL(
              string: "https://www.metmuseum.org/about-the-met/policies-and-documents/open-access")!
          )
        }
      }.padding(30)
    }.frame(width: 500, height: 650).background(surface).preferredColorScheme(.dark)
  }
}
@MainActor final class Speaker: ObservableObject {
  let voice = AVSpeechSynthesizer()
  func play(_ s: String) {
    voice.stopSpeaking(at: .immediate)
    let u = AVSpeechUtterance(string: s)
    u.rate = 0.47
    u.voice = AVSpeechSynthesisVoice(language: "en-US")
    voice.speak(u)
  }
  func stop() { voice.stopSpeaking(at: .immediate) }
}
struct SidePanel: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var guide: Guide
  @ObservedObject var lens: Lens
  @StateObject private var speaker = Speaker()
  let w: Work
  @State var tour = 0
  @State var showAccount = false
  @State private var related: [Work] = []
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Picker("", selection: $lib.ask) {
          Text(lib.looking ? "A closer look" : lib.course == nil ? "About" : "Lesson").tag(false)
          Text("Ask the guide").tag(true)
        }.labelsHidden().pickerStyle(.segmented)
        Tool("xmark", "Close panel") { lib.panel = false }
      }.padding(.horizontal, 18).padding(.vertical, 14)
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          if !lib.ask, let course = lib.course {
            LessonView(speaker: speaker, lens: lens, w: w, tour: course)
            Divider()
            credits
            if let previous = lib.pair {
              Kicker("Previous stop")
              Text(previous.title + " · " + previous.artist).foregroundStyle(soft)
              if let photo = previous.imageCredit { PhotoCredit(photo: photo) }
              if let credit = previous.imported?.credit { SourceCredit(credit: credit, source: previous.source) }
            }
          } else {
            workInfo
            if lib.ask {
              questions
            } else if lib.looking {
              CloserReading(lens: lens, w: w)
            } else {
              details
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(22)
      }.textSelection(.enabled)
      if !lib.ask, let course = lib.course { LessonFooter(tour: course) }
      if lib.ask && guide.hasSignIn {
        VStack(alignment: .leading, spacing: 10) {
          if lens.region != nil {
            Button("Clear selected detail") { lens.pick() }
          } else {
            Button(lens.selecting ? "Cancel selection" : "Select a detail") { lens.pick() }
          }
          HStack(alignment: .bottom) {
            TextField("Ask about this view…", text: $guide.draft, axis: .vertical).lineLimit(
              1...5
            ).textFieldStyle(.plain).onSubmit { submit(guide.draft) }
            Tool(
              guide.answering ? "stop.fill" : "arrow.up.circle.fill",
              guide.answering ? "Stop" : "Send"
            ) { if guide.answering { guide.stop() } else { submit(guide.draft) } }.disabled(
              !guide.answering && (lens.image == nil || guide.draft.isEmpty || guide.busy))
          }.padding(9).background(dim, in: RoundedRectangle(cornerRadius: 12))
          HStack {
            Text("Using ChatGPT plan")
            Spacer()
            Link("Manage usage", destination: usageURL)
          }.font(.caption)
        }.padding(16).background(ink)
      }
    }.frame(width: 350).background(surface).onDisappear { speaker.stop() }
      .onChange(of: guide.conversationOwner) { _, _ in speaker.stop() }
  }
  @ViewBuilder var workInfo: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(w.title).font(serif(27)).fixedSize(horizontal: false, vertical: true)
      if w.artist == Building.uncredited {
        Text(w.artist).foregroundStyle(soft)
      } else {
        Button(w.artist) { lib.byArtist(w.artist) }.buttonStyle(.plain).foregroundStyle(gold)
      }
    }
    credits
  }
  @ViewBuilder var credits: some View {
    if !w.bio.isEmpty { Text(w.bio).font(.caption).foregroundStyle(soft) }
    if let place = w.mapPlace {
      Button { lib.showWorldMap(at: w) } label: {
        Label(w.building == nil ? "Origin · " + place.name : "Show on world map", systemImage: "map")
      }.buttonStyle(.plain).foregroundStyle(gold).help("Show on world map")
    }
    if let photo = w.imageCredit { PhotoCredit(photo: photo) }
    if let credit = w.imported?.credit { SourceCredit(credit: credit, source: w.source) }
    if let url = w.building?.recordURL { Link("Site record on Wikidata ↗", destination: url).font(.caption) }
  }
  func submit(_ s: String) { guide.ask(s, w: w, lens: lens, library: lib) }
  @ViewBuilder var questions: some View {
    if !guide.hasSignIn {
      AccountView()
    } else {
      DisclosureGroup("Account and model", isExpanded: $showAccount) {
        AccountView().padding(.top, 8)
      }
      if !showAccount, !guide.status.isEmpty { Text(guide.status).foregroundStyle(gold) }
    }
    Text(
      "When you ask, OpenAI receives a reduced image, the visible or selected detail, artwork context, learning preferences and recent questions and answers for this work."
    ).font(.caption).foregroundStyle(soft)
    if let source = w.source { Link("Check the original record ↗", destination: source) }
    if guide.hasSignIn {
      ForEach(
        [
          "What should I notice first?", w.building == nil ? "What was happening when this was painted?" : "How does the building shape movement?",
          "Explain the technique in this detail.",
        ], id: \.self
      ) { s in
        Button {
          submit(s)
        } label: {
          Text(s).multilineTextAlignment(.leading).padding(12).frame(
            maxWidth: .infinity, alignment: .leading
          ).background(dim, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain).disabled(guide.answering || lens.image == nil || guide.busy)
      }
    }
    if guide.answering, guide.current == w.id {
      if guide.reply.isEmpty {
        Text("Looking closely…").foregroundStyle(soft)
      } else {
        GuideAnswer(source: guide.reply)
      }
    }
    if guide.needsRestore {
      Button("Show past questions") { guide.showAccount() }
        .disabled(guide.busy || guide.answering)
    }
    let owner = guide.conversationOwner
    let items = lib.archive.conversations(for: owner)[w.id] ?? []
    if let owner, !items.isEmpty {
      HStack {
        Kicker("Past questions")
        Spacer()
        Button("Clear") {
          guard owner == guide.conversationOwner else { return }
          speaker.stop()
          lib.archive.clearConversation(w.id, owner: owner)
          lib.write()
        }.disabled(guide.answering || guide.busy)
      }
    }
    ForEach(items.reversed()) { item in
      let answer = GuideAnswer(source: item.answer)
      VStack(alignment: .leading, spacing: 12) {
        Text(item.question).font(.system(size: 14, weight: .semibold)).foregroundStyle(gold)
          .lineSpacing(2)
        answer
        HStack {
          if let r = item.region { Button("Revisit") { lens.canvas?.focus(r) } }
          Button("Read aloud") { speaker.play(answer.spokenText) }
          Button("Stop") { speaker.stop() }
        }
      }
    }
  }
  @ViewBuilder var details: some View {
    VStack(alignment: .leading, spacing: 6) {
      ForEach([w.year, w.medium, w.size, w.museum].filter { !$0.isEmpty }, id: \.self) {
        Text($0).foregroundStyle(soft)
      }
      if let url = w.source, w.imageCredit == nil, w.imported?.credit == nil {
        let commons = w.wikimedia || (w.featured && !w.external && Int(w.id) == nil)
        Link(w.fromSourceFile ? "Source record ↗" : commons ? "Wikimedia Commons ↗" : "Museum record ↗", destination: url)
      }
      if !lens.pixels.isEmpty { Text(lens.pixels + " px").font(.caption).foregroundStyle(soft) }
    }
    Divider()
    if w.featured {
      Button("A closer look") {
        lib.looking = true
        lib.revealed = false
      }
    }
    LinkedWorks(w: w)
    Kicker("Look closer")
    let note =
      w.text.isEmpty
      ? "Where does your eye go first? Compare the light and edges there with the background. What has the artist chosen to emphasize?"
      : w.text
    Text(note).font(.system(size: 15)).lineSpacing(5)
    if w.featured {
      HStack {
        ForEach(0..<2, id: \.self) { i in
          Button("Detail \(i+1)") {
            lens.focus(w.points[i])
            tour = i + 1
          }.tint(tour == i + 1 ? gold : nil)
        }
        Button("Whole") {
          lens.fit()
          tour = 0
        }
      }.disabled(lens.image == nil)
    }
    HStack {
      Button {
        speaker.play(note)
      } label: {
        Label("Listen", systemImage: "speaker.wave.2")
      }
      Button("Stop") { speaker.stop() }
    }
    if let text = styles[w.movement] {
      Divider()
      Kicker(w.movement)
      Text(text).foregroundStyle(soft).lineSpacing(4)
      Button("Explore " + w.movement) {
        lib.close()
        lib.browse(.movement(w.movement))
      }
    }
    if !w.otherMovements.isEmpty {
      Kicker("Also in")
      ForEach(w.otherMovements, id: \.self) { name in
        Button(name) {
          lib.close()
          lib.browse(.movement(name))
        }
      }
    }
    if !w.tags.isEmpty { Text(w.tags).font(.caption).foregroundStyle(soft) }
    Divider()
    Kicker("Personal notes")
    TextField(
      "What caught your eye?",
      text: Binding(
        get: { lib.archive.notes[w.workID] ?? "" },
        set: {
          lib.archive.notes[w.workID] = $0
          lib.write()
        }), axis: .vertical
    ).lineLimit(3...9).textFieldStyle(.roundedBorder)
    HStack {
      Button("Bookmark view") {
        lib.archive.spots[w.id] = lens.canvas?.visible
        lib.write()
      }
      if let r = lib.archive.spots[w.id] {
        Button("Revisit") { lens.canvas?.focus(r) }
        Button("Remove") {
          lib.archive.spots[w.id] = nil
          lib.write()
        }
      }
    }
    Divider()
    HStack {
      Kicker("Keep exploring")
      Spacer()
      if related.count >= 6 {
        Tool("arrow.clockwise", "Show three other creators") {
          related = Array(related.dropFirst(3) + related.prefix(3))
        }
      }
    }.onAppear {
      if related.isEmpty { related = lib.explorationQueue(for: w) }
    }
    ForEach(related.prefix(3)) { a in
      Button {
        lib.active = a
        lib.viewing = a.building == nil ? lib.feature : lib.buildings
        lib.pair = nil
      } label: {
        HStack(spacing: 11) {
          Artwork(w: a).frame(width: 55, height: 55).clipShape(RoundedRectangle(cornerRadius: 5))
          VStack(alignment: .leading, spacing: 5) {
            Text(a.title).lineLimit(2)
            Text(a.artist).font(.caption).foregroundStyle(soft)
          }
          Spacer()
        }.contentShape(Rectangle())
      }.buttonStyle(.plain)
    }
  }
}
