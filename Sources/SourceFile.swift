import Foundation

// Version 1 is data only. Every image URL is explicit, including additional scans.
struct SourceFile: Codable, Identifiable {
  let version: Int
  let id: String
  let name: String
  let artist: String?
  let bio: String?
  let tags: [String]?
  let works: [Entry]
  let tours: [Course]?

  struct Entry: Codable {
    let id: String
    let title: String
    let image: URL
    let preview: URL?
    let page: URL?
    let artist: String?
    let bio: String?
    let year: String?
    let medium: String?
    let dimensions: String?
    let movement: String?
    let tags: [String]?
    let ratio: Double?
    let views: [Image]?
    let credit: Credit?
  }

  struct Credit: Codable, Hashable {
    let name: String
    let license: String
    let terms: URL

    var valid: Bool {
      !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && !license.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && SourceFile.validURL(terms)
    }
  }

  struct Image: Codable, Hashable {
    let image: URL
    let preview: URL?
    let ratio: Double?
  }

  static func validURL(_ url: URL) -> Bool {
    guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
      parts.scheme == "https", parts.user == nil, parts.password == nil,
      parts.port == nil || parts.port == 443, let host = parts.percentEncodedHost?.lowercased(),
      host == url.host?.lowercased(), !host.hasSuffix(".local"), !host.hasSuffix(".localhost"),
      !host.hasSuffix(".internal"), host.utf8.count <= 253
    else { return false }
    return host.range(
      of: #"^(?:[a-z0-9][a-z0-9-]{0,62}\.)+[a-z]{2,63}$"#,
      options: .regularExpression) != nil
  }

  static func read(_ url: URL) throws -> SourceFile {
    let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard url.isFileURL, values.isRegularFile == true, let size = values.fileSize, size <= 32 << 20
    else { throw Problem.reason("Choose a JSON file up to 32 MB.") }
    do {
      return try JSONDecoder().decode(SourceFile.self, from: Data(contentsOf: url))
    } catch let error as DecodingError {
      let field: String
      switch error {
      case .keyNotFound(let key, let context): field = (context.codingPath + [key]).map(\.stringValue).joined(separator: " → ")
      case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
        field = context.codingPath.map(\.stringValue).joined(separator: " → ")
      @unknown default: field = ""
      }
      throw Problem.reason(field.isEmpty ? "Choose a valid Vesper source JSON file." : "Check the source field \(field).")
    }
  }

  func records() throws -> [Work] {
    guard version == 1 else { throw Problem.reason("Unsupported source version \(version). Use version 1.") }
    guard id.range(of: #"^[a-z][a-z0-9_]{0,47}$"#, options: .regularExpression) != nil,
      !["cma", "nga", "sia", "wd", "commons", "local", "photo"].contains(id),
      !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !works.isEmpty
    else { throw Problem.reason("Provide a source name, a short lowercase source ID and at least one work.") }
    var seen = Set<String>()
    let records = try works.map { item in
      let creator = (item.artist ?? artist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      guard item.id.range(of: #"^[A-Za-z0-9_-]{1,96}$"#, options: .regularExpression) != nil,
        seen.insert(item.id.lowercased()).inserted, !creator.isEmpty, !creator.contains("|"),
        !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else { throw Problem.reason("Check the unique ID, artist and title for work “\(item.id)”.") }
      let images = [Image(image: item.image, preview: item.preview, ratio: item.ratio)] + (item.views ?? [])
      let record = ImportedItem(key: "\(id)-\(item.id)", images: images, movement: item.movement, credit: item.credit)
      guard item.credit?.valid ?? true else {
        throw Problem.reason("Check the image credit and HTTPS license link for “\(item.title)”.")
      }
      guard images.count <= 64, images.allSatisfy({
        Self.validURL($0.image) && ($0.preview.map(Self.validURL) ?? true) && (0.01...100).contains($0.ratio ?? 1)
      }), item.page.map(Self.validURL) ?? true
      else { throw Problem.reason("Check the HTTPS URLs, ratios and number of views for “\(item.title)”.") }
      let labels = (tags ?? []) + (item.tags ?? [])
      let row = ["", item.title, creator, item.year ?? "", item.medium ?? "", item.dimensions ?? "",
        name, labels.joined(separator: "|"), item.bio ?? bio ?? "", "", (item.page ?? item.image).absoluteString, "", ""]
      return record.view(0, row: row)
    }
    if let tours {
      let members = Set(records.map(\.id))
      var ids = Set<String>()
      for tour in tours {
        guard tour.id.hasPrefix("source-\(id)-"), ids.insert(tour.id).inserted,
          !tour.isAI, !tour.title.isEmpty, !tour.lessons.isEmpty,
          Set(tour.lessons.map(\.workID)).count == tour.lessons.count,
          tour.lessons.allSatisfy({ members.contains($0.workID) })
        else { throw Problem.reason("Check the tour ID and artwork references in this source.") }
      }
    }
    return records
  }
}

struct ImportedItem: Hashable, Codable {
  let key: String
  let images: [SourceFile.Image]
  let movement: String?
  let credit: SourceFile.Credit?

  func view(_ index: Int, row: [String]) -> Work {
    var fields = row
    let file = images[index]
    fields[0] = "\(key)-\(index)"
    fields[9] = file.image.absoluteString
    fields[11] = (file.preview ?? file.image).absoluteString
    fields[12] = String(file.ratio ?? 1)
    return Work(row: fields, imported: self)
  }
}

extension Work {
  // Older offline saves used the same IDs and row layout without an ImportedItem.
  var fromSourceFile: Bool { imported != nil || id.hasPrefix("pan-") }

  var validSourceRecord: Bool {
    guard row.count == 13, id.range(of: #"^[a-z][a-z0-9_]{0,47}-[A-Za-z0-9_-]{1,96}-[0-9]{1,2}$"#,
      options: .regularExpression) != nil, let source, SourceFile.validURL(source)
    else { return false }
    guard let imported else {
      return id.hasPrefix("pan-") && originalURL.map(SourceFile.validURL) == true
    }
    guard let last = id.split(separator: "-").last, let index = Int(last),
      imported.credit?.valid ?? true, imported.images.indices.contains(index), imported.images.count <= 64,
      SourceFile.validURL(imported.images[index].image),
      imported.images[index].preview.map(SourceFile.validURL) ?? true
    else { return false }
    return imported.view(index, row: row) == self
  }

  var imageCacheKey: String {
    fromSourceFile && row.count == 13 ? "\(id)|\(row[9])|\(row[11])" : id
  }
}
