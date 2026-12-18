import SwiftUI

struct PrivacyControls: View {
  @EnvironmentObject var guide: Guide
  @EnvironmentObject var lib: Library
  @EnvironmentObject var tv: TVSession
  @State private var account: (id: String, label: String)?
  @State private var deleting = false
  @State private var failure = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Kicker("Privacy")
      Text("Vesper stores notes and chats as readable text on this Mac. Sign out before removing data. These controls only affect this Mac.")
        .font(.callout).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
      HStack {
        if !guide.accounts.isEmpty {
          Menu("Forget account…") {
            ForEach(guide.accounts, id: \.0) { id, label in
              Button(label) { account = (id, label) }
            }
          }.fixedSize()
          .alert("Forget this account?", isPresented: Binding(
            get: { account != nil }, set: { if !$0 { account = nil } }
          ), presenting: account) { entry in
            Button("Forget", role: .destructive) {
              do { try guide.forgetAccount(entry.id, library: lib) }
              catch { failure = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
          } message: { entry in
            Text("Remove \(entry.label) and permanently delete its local guide chats? Your shared library and other accounts will stay.")
          }
        }
        Button("Delete local data…", role: .destructive) { deleting = true }
          .disabled(!lib.pending.isEmpty || tv.progress != nil)
          .alert("Delete Vesper data and quit?", isPresented: $deleting) {
            Button("Delete and Quit", role: .destructive) {
              do {
                try guide.eraseLocalData(lib)
                tv.stop()
                NSApp.terminate(nil)
              } catch { failure = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
          } message: {
            Text("Permanently delete all accounts’ local chats, notes, history, tours, settings, saved account details and library images, including copies imported by older versions. Originals outside Vesper and backups stay intact.")
          }
      }.disabled(!guide.canManageData)
      if !failure.isEmpty { Text(failure).foregroundStyle(gold) }
    }
  }
}
