import Foundation
import ImageIO

/// Both the object lookup and the preview download can fail during a page load.
actor MuseumImages {
  struct Record: Decodable {
    let isPublicDomain: Bool
    let primaryImage: String?
    let primaryImageSmall: String?
  }

  typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)
  private let fetch: Fetch
  init(fetch: @escaping Fetch = { try await museumNetwork.data(for: $0) }) {
    self.fetch = fetch
  }

  // HTTP/2 multiplexes many requests on one connection. Limit requests per
  // server, independently of URLSession's connection limit.
  private final class Lane {
    var active = 0
    var waiting = [CheckedContinuation<Void, Never>]()
    var resumeAt = ContinuousClock.now
  }
  private var lanes = [String: Lane]()

  #if DEBUG
    func isCoolingDown(_ host: String) -> Bool {
      guard let lane = lanes[host] else { return false }
      return lane.resumeAt > .now
    }
  #endif

  private func acquire(_ lane: Lane) async {
    if lane.active < 4 {
      lane.active += 1
    } else {
      await withCheckedContinuation { lane.waiting.append($0) }
    }
  }

  private func release(_ lane: Lane) {
    if lane.waiting.isEmpty {
      lane.active -= 1
    } else {
      lane.waiting.removeFirst().resume()
    }
  }

  private func retryAfter(_ response: HTTPURLResponse) -> Double? {
    guard let value = response.value(forHTTPHeaderField: "Retry-After") else { return nil }
    if let seconds = Double(value), seconds.isFinite, seconds >= 0 { return seconds }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    return formatter.date(from: value).map { max(0, $0.timeIntervalSinceNow) }
  }

  private func attempt(_ url: URL, endpoint: MuseumEndpoint, lane: Lane, delay: Double) async throws -> Data {
    await acquire(lane)
    defer { release(lane) }
    while lane.resumeAt > .now {
      // Keep long museum cooldowns, but don't leave the viewer spinning.
      if lane.resumeAt > ContinuousClock.now + .seconds(15) {
        throw Problem.reason("The museum is busy. Please try later.")
      }
      try await Task.sleep(until: lane.resumeAt, clock: .continuous)
    }
    try Task.checkCancellation()
    // Only validated data goes into Pictures' memory cache.
    let (data, response) = try await fetch(
      URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
    guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    let allowed = endpoint == .importedImage ? url == http.url : MuseumEndpoint.allowsRedirect(from: url, to: http.url)
    guard allowed else { throw URLError(.badURL) }
    switch http.statusCode {
    case 200: return data
    case 408, 429, 500...599:
      let wait = retryAfter(http)
      if http.statusCode == 429 || http.statusCode == 503 || wait != nil {
        lane.resumeAt = max(
          lane.resumeAt, ContinuousClock.now + .seconds(min(86400, max(delay, wait ?? 0))))
      }
      throw URLError(.resourceUnavailable)
    default:
      throw Problem.reason("The museum could not provide this image (HTTP \(http.statusCode)).")
    }
  }

  private func load<T>(_ url: URL, as endpoint: MuseumEndpoint, parse: (Data) -> T?) async throws -> T {
    guard endpoint.allows(url), let host = url.host else { throw URLError(.badURL) }
    let lane = lanes[host] ?? Lane()
    lanes[host] = lane
    for index in 0...2 {
      try Task.checkCancellation()
      let delay = [0.5, 1.5, 3.0][index] + Double.random(in: 0...0.25)
      do {
        let data = try await attempt(url, endpoint: endpoint, lane: lane, delay: delay)
        guard let result = parse(data) else { throw URLError(.cannotDecodeContentData) }
        return result
      } catch let error as URLError {
        guard index < 2,
          [
            .timedOut, .networkConnectionLost, .cannotConnectToHost,
            .dnsLookupFailed, .cannotFindHost, .resourceUnavailable, .badServerResponse,
            .cannotDecodeContentData, .cannotParseResponse,
          ].contains(error.code)
        else { throw error }
        // Release the slot before waiting, so other tiles can make progress.
        try await Task.sleep(for: .seconds(delay))
      }
    }
    throw URLError(.resourceUnavailable)
  }

  func metadata(_ url: URL) async throws -> Data {
    try await load(url, as: .metadata) { $0 }
  }

  func record(_ url: URL) async throws -> Record {
    try await load(url, as: .metadata) { try? JSONDecoder().decode(Record.self, from: $0) }
  }

  func image(_ url: URL, imported: Bool = false) async throws -> Data {
    try await load(url, as: imported ? .importedImage : .image) { data in
      guard let source = CGImageSourceCreateWithData(data as CFData, nil),
        CGImageSourceGetStatus(source) == .statusComplete, CGImageSourceGetCount(source) > 0
      else { return nil }
      if imported {
        guard data.count <= 100 << 20,
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int,
          let height = properties[kCGImagePropertyPixelHeight] as? Int,
          (1...30000).contains(width), (1...30000).contains(height), width * height <= 120_000_000
        else { return nil }
      }
      return data
    }
  }
}
