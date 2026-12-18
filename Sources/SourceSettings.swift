import SwiftUI
import UniformTypeIdentifiers

struct SourceSettings: View {
  @EnvironmentObject private var lib: Library
  @State private var choosing = false
  @State private var reading = false
  @State private var candidate: SourceFile?
  @State private var failure: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Kicker("Image sources")
        Spacer()
        if reading || lib.updatingSources { ProgressView().controlSize(.small) }
        Button("Add Source…") { choosing = true }
      }
      Text("Add a JSON catalog to Explore. Removing a source keeps your saved images in Collection.")
        .font(.callout).foregroundStyle(soft).fixedSize(horizontal: false, vertical: true)
      ForEach(lib.sources.files) { file in
        HStack {
          VStack(alignment: .leading, spacing: 3) {
            Text(file.name).lineLimit(2)
            Text(file.works.count == 1 ? "1 work" : "\(file.works.count.formatted()) works")
              .font(.caption).foregroundStyle(soft)
          }
          Spacer()
          Button("Remove") { update(lib.sources.files.filter { $0.id != file.id }) }
            .help("Remove \(file.name) from Explore")
        }
      }
      if let error = failure ?? lib.sourceFailure {
        Text(error).font(.callout).foregroundStyle(gold).textSelection(.enabled)
      }
    }
    .disabled(reading || lib.updatingSources || lib.sourceFailure != nil || !lib.canWrite)
    .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
      reading = true
      failure = nil
      Task {
        defer { reading = false }
        do {
          let url = try result.get()
          candidate = try await Task.detached(priority: .userInitiated) {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let file = try SourceFile.read(url)
            _ = try file.records()
            return file
          }.value
        } catch { failure = error.localizedDescription }
      }
    }
    .alert("Import image source?", isPresented: Binding(
      get: { candidate != nil }, set: { if !$0 { candidate = nil } }
    ), presenting: candidate) { file in
      let replacing = lib.sources.files.contains { $0.id == file.id }
      Button(replacing ? "Replace Source" : "Add Source") {
        update(lib.sources.files.filter { $0.id != file.id } + [file])
      }
      Button("Cancel", role: .cancel) {}
    } message: { file in
      let hosts = Set(file.works.flatMap { item in
        [item.image.host, item.preview?.host] + (item.views ?? []).flatMap { [$0.image.host, $0.preview?.host] }
      }.compactMap { $0 }).sorted().joined(separator: ", ")
      let prior = lib.sources.files.first { $0.id == file.id }
      let tours = file.tours?.count ?? 0
      let tourCount = tours == 0 ? "" : (tours == 1 ? " · 1 tour" : " · \(tours) tours")
      Text("\(file.name) · \(file.works.count.formatted()) works\(tourCount)\nImages load as you browse from \(hosts)." +
        (prior.map { "\nThis replaces \($0.name). Saved files stay in Collection." } ?? ""))
    }
  }

  private func update(_ files: [SourceFile]) {
    failure = nil
    Task {
      do { try await lib.updateSources(files) }
      catch { failure = error.localizedDescription }
    }
  }
}
