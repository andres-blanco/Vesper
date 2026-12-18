import Foundation

enum MuseumEndpoint {
  case image, metadata, importedImage

  func allows(_ url: URL?) -> Bool {
    guard let url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
      parts.scheme?.lowercased() == "https", parts.user == nil, parts.password == nil,
      parts.port == nil || parts.port == 443, let host = parts.percentEncodedHost?.lowercased(),
      host == url.host?.lowercased()
    else { return false }
    switch self {
    case .importedImage: return SourceFile.validURL(url)
    case .image:
      return ["images.metmuseum.org", "openaccess-cdn.clevelandart.org", "api.nga.gov",
        "ids.si.edu", "upload.wikimedia.org", "thumb.wikimedia.org"].contains(host)
    case .metadata:
      return ["collectionapi.metmuseum.org", "openaccess-api.clevelandart.org",
        "www.wikidata.org", "query.wikidata.org", "commons.wikimedia.org"].contains(host)
    }
  }

  static func allowsRedirect(from origin: URL?, to target: URL?) -> Bool {
    if image.allows(origin) { return image.allows(target) }
    return metadata.allows(origin) && metadata.allows(target) && origin?.host == target?.host
  }
}

// Keep discovery and images separate from the authenticated guide session.
private final class MuseumRedirects: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    let allowed = MuseumEndpoint.allowsRedirect(from: task.originalRequest?.url, to: request.url)
    completionHandler(allowed ? request : nil)
  }
}

let museumNetwork: URLSession = {
  let config = URLSessionConfiguration.ephemeral
  config.httpShouldSetCookies = false
  config.urlCredentialStorage = nil
  config.urlCache = nil
  config.timeoutIntervalForRequest = 35
  config.httpMaximumConnectionsPerHost = 4
  return URLSession(configuration: config, delegate: MuseumRedirects(), delegateQueue: nil)
}()
