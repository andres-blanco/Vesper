import SwiftUI

extension Library {
  var emptyShelf: String {
    switch shelf {
    case "Bookmarks": return "Use the bookmark in the viewer to keep a work here without downloading it."
    case "Recent": return "Works you open appear here when history is enabled."
    case "Notes": return "Write a note in About or during a lesson."
    case "Conversations": return "Ask the guide about a work to start a conversation."
    case "Groups": return "Right-click a saved image and choose Organize in groups."
    case "Details": return "Use Bookmark view in About to save a detail."
    default: return "Use the heart to save a work for offline viewing."
    }
  }
}
struct Shelves: View {
  @EnvironmentObject var lib: Library
  @State var deleting = false
  var body: some View {
    HStack(spacing: 18) {
      Menu {
        ForEach(
          ["Saved", "Bookmarks", "Groups", "Recent", "Searches", "Details", "Notes", "Conversations"], id: \.self
        ) { shelf in
          Button {
            lib.rememberQuery()
            lib.shelf = shelf
            lib.query = ""
            lib.filterLimit = 40
            if shelf == "Groups" { lib.albumID = lib.archive.groups?.first?.id }
          } label: {
            if shelf == lib.shelf { Label(shelf, systemImage: "checkmark") } else { Text(shelf) }
          }
        }
      } label: {
        Text("Browse collection")
      }.menuStyle(.borderlessButton).fixedSize()
      if ["Searches", "Recent"].contains(lib.shelf) {
        Button("Clear…") { deleting = true }.buttonStyle(.plain).foregroundStyle(soft)
      }
      if lib.shelf == "Groups", let groups = lib.archive.groups, !groups.isEmpty {
        Menu {
          ForEach(groups) { group in
            Button(group.name) {
              lib.albumID = group.id
              lib.query = ""
              lib.filterLimit = 40
            }
          }
          Divider()
          Button("Delete group…", role: .destructive) { deleting = true }
            .disabled(!groups.contains { $0.id == lib.albumID })
        } label: {
          Text(groups.first { $0.id == lib.albumID }?.name ?? "Choose a group").lineLimit(1)
        }.menuStyle(.borderlessButton).frame(maxWidth: 180)
          .help("Right-click a saved image to organize it in groups")
      }
    }
    .alert(
      lib.shelf == "Groups" ? "Delete this group?" : "Clear \(lib.shelf.lowercased())?",
      isPresented: $deleting
    ) {
      Button("Cancel", role: .cancel) {}
      Button("Remove", role: .destructive) {
        if lib.shelf == "Groups" {
          lib.archive.groups?.removeAll { $0.id == lib.albumID }
          lib.albumID = lib.archive.groups?.first?.id
        } else if lib.shelf == "Recent" {
          lib.archive.recent = []
        } else {
          lib.archive.searches = []
        }
        lib.write()
      }
    } message: {
      Text("Your saved paintings, notes and tours will remain.")
    }
  }
}
struct SearchArchive: View {
  @EnvironmentObject var lib: Library
  var body: some View {
    let searches = lib.archive.searches ?? []
    if searches.isEmpty { Text("Search for a work or creator with ⌘K.").foregroundStyle(soft) }
    ForEach(searches, id: \.self) { q in
      HStack {
        Button {
          lib.switchSection("Explore")
          lib.query = q
        } label: {
          HStack {
            Image(systemName: "clock.arrow.circlepath").foregroundStyle(gold)
            Text(q).font(.system(size: 16))
            Spacer()
          }.contentShape(Rectangle())
        }.buttonStyle(.plain)
        Tool("xmark", "Forget search") {
          lib.archive.searches?.removeAll { $0 == q }
          lib.write()
        }
      }
      Divider()
    }
  }
}
struct GroupSheet: View {
  @EnvironmentObject var lib: Library
  let w: Work
  @State var name = ""
  @Environment(\.dismiss) var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text("Organize in groups").font(serif(25))
        Spacer()
        Button("Done") { dismiss() }
      }
      Text(w.title).lineLimit(2).foregroundStyle(soft)
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          ForEach(lib.archive.groups ?? []) { album in
            Button {
              guard let i = lib.archive.groups?.firstIndex(where: { $0.id == album.id }) else {
                return
              }
              if album.ids.contains(w.id) {
                lib.archive.groups?[i].ids.removeAll { $0 == w.id }
              } else {
                lib.archive.groups?[i].ids.append(w.id)
              }
              lib.write()
            } label: {
              Label(
                album.name,
                systemImage: album.ids.contains(w.id) ? "checkmark.circle.fill" : "circle"
              ).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
          }
        }
      }.frame(height: 140)
      let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
      HStack {
        TextField("New group", text: $name)
        Button("Create and add") {
          lib.archive.groups = (lib.archive.groups ?? []) + [Album(name: clean, ids: [w.id])]
          name = ""
          lib.write()
        }.disabled(
          clean.isEmpty
            || (lib.archive.groups ?? []).contains {
              $0.name.localizedCaseInsensitiveCompare(clean) == .orderedSame
            })
      }
    }.padding(28).frame(width: 430).background(surface)
  }
}
struct TasteSheet: View {
  @EnvironmentObject var lib: Library
  @Environment(\.dismiss) var dismiss
  @State var reset = false
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text("My taste").font(serif(32))
        Spacer()
        Button("Cancel") { dismiss() }
        Button("Save") {
          lib.finishSetup(lib.draft)
          dismiss()
        }.keyboardShortcut(.defaultAction)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          Text(lib.draft.summary).foregroundStyle(soft).lineSpacing(3)
          ScrollView(.horizontal, showsIndicators: false) {
            HStack {
              ForEach(lib.draft.picks, id: \.self) { id in
                if let w = lib.record(id) {
                  Artwork(w: w).frame(width: 74, height: 74).clipShape(
                    RoundedRectangle(cornerRadius: 6)
                  ).help(w.title)
                }
              }
            }
          }
          if lib.pausedIntroduction {
            Button("Resume introduction") { lib.resumeIntroduction() }
          } else {
            HStack {
              Button("Revise my picks") { lib.editProfile() }
              Button("Try three fresh rounds") {
                lib.draft.picks = []
                lib.editProfile()
              }
            }
            Text(
              "Your current picks stay in place until you save. Your notes, saved works and lesson progress stay with you."
            ).foregroundStyle(soft).font(.callout)
          }
          Choices()
          Divider()
          Kicker("Already explored")
          Text(
            (lib.archive.studied ?? []).isEmpty
              ? "Your journey chapters will appear here."
              : (lib.archive.studied ?? []).joined(separator: "  ·  ")
          ).foregroundStyle(soft)
          Text(
            "\(lib.archive.understood?.count ?? 0) closer looks  ·  \(lib.archive.recent?.count ?? 0) recent works"
          ).foregroundStyle(soft)
          Toggle(
            "Remember recent works and searches on this Mac",
            isOn: Binding(
              get: { lib.archive.rememberHistory != false },
              set: {
                lib.archive.rememberHistory = $0
                lib.write()
              }))
          Toggle(
            "Personalize questions and custom tours",
            isOn: Binding(
              get: { lib.archive.tailorAI == true },
              set: {
                lib.archive.tailorAI = $0
                lib.write()
              }))
          Text(
            "When enabled, asking the guide or creating a tour also shares your level, interests, visual themes and chapter topics with OpenAI. Your history and picks stay here. These switches save immediately."
          ).font(.callout).foregroundStyle(soft).lineSpacing(3)
          Button("Reset my taste…") { reset = true }
        }
      }
    }.padding(26).frame(
      width: 545, height: min(730, (NSScreen.main?.visibleFrame.height ?? 800) - 65)
    ).background(surface)
      .alert("Reset your taste and learning journey?", isPresented: $reset) {
        Button("Cancel", role: .cancel) {}
        Button("Reset", role: .destructive) {
          lib.archive.profile = nil
          lib.archive.introduction = nil
          lib.roundTwo = []
          lib.roundOne = []
          lib.roundThree = []
          lib.roundBasis = [:]
          lib.archive.tourProgress?["seeing"] = nil
          lib.archive.journey = nil
          lib.archive.recent = []
          lib.archive.searches = []
          lib.archive.understood = []
          lib.archive.studied = []
          lib.archive.tailorAI = false
          lib.draft = Taste()
          lib.write()
          lib.setupStep = 0
          dismiss()
        }
      } message: {
        Text(
          "This clears your choices, history and Learning to see progress. Saved art, groups, notes, conversations and other tours stay on this Mac."
        )
      }
  }
}
