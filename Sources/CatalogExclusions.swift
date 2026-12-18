import CryptoKit
import Foundation

// Keep previously removed files out of discovery even when a provider returns a
// different work ID. Store fingerprints of Commons filenames, without source URLs.
enum CatalogExclusions {
  static let ids: Set<String> = [
    "548355", "cma-135420", "cma-172784", "nga-50565", "wd-Q27950651", "commons-4496915",
    "afklint", "cubism", "jupiter", "kandinsky", "palais", "rivera", "sun", "torres",
    "photo-28333510", "photo-63303978", "photo-63303984", "photo-63303990",
    "photo-16048810", "photo-5183733", "photo-16243718", "photo-4496912", "photo-4496913",
    "photo-102743535", "photo-88385065", "photo-28483685", "photo-4496915", "photo-40996026",
  ]

  private static let filenames: Set<String> = [
    "7okjw5emR1P4FuE61AEB2+lV7uTbLC2Qz/kPGed0i1k=",
    "BcWL2gJlg7CxW41DcL8NHSyIJW3k8ySnHeiMHY+1FUQ=",
    "C30XXYWG9fodh+A+cLBaSBKcjfvQij9OuMPQedXtNPM=",
    "Ca6Y+4ZfY2AZ1HzTYopfVJ3mNo7kWzvPf9IvahOdX8Q=",
    "DI4oDnzteM9X83T1CLyBO26rsU7MhoPZz+Gn2HU/wCw=",
    "EixhM7G4X7QGTF2EaUBNWwMuDg1uaql1S1W6LlIrXNI=",
    "FgODS0xzPBOw2tFiwPHzmorlA8+WU8WLtY2zWxzq6j4=",
    "GOmeA2s1/kRKyCHIJAeIm1nV9NXjYe5naGqnRGyhLrA=",
    "GTINTsjL43b8BoVDp3zV4MCWtg9rSaSrEHmRLBkmxPg=",
    "LBs+uPY8dQJpp6XLHIsKFsx4ckYJMM7w1IEj57+s33s=",
    "M1GiV27jHD03A6wlVD0gTvgSHL0JX36sRecHp48l4ys=",
    "SAQqBjAWNqbz/qNVtXCzw3+uSpfd0x0WTyG0cHALqZg=",
    "YenX3h+syIL3YIyq/Y1gNGW9kC5+sK7noQblFcS6WGw=",
    "dgB7UnYZB7vI7S+YWl+VCOo9+nd2o0W++XUDBZOzkeg=",
    "jd0TU6OnKwLjvxtnZ8jeDLXB2U2YNmESX8H3is4EiBQ=",
    "mOf2+fwOUGf5zjNZjRAbsnYuAHi+wtM3N47/FuCnXBg=",
    "oD6xBVQKBlee14Bwt/Y2LqxplGQkuCjXPBJjs2NhO34=",
    "osv2TrvBHoZo8RLH5TdhEEomNp0msd79aI9EkBblsSk=",
    "pBmuRfgF0JppTdEk8/tm/gQ//PRSwlpC0EfW5M58JME=",
    "uuWIbx6ICfp+r2P06HSgQKLiMXWp3BkJbHbDTzF2his=",
    "xtUmKWb1QKUP9My8Xu8cJfXuMBGtYnwZ9aeqroJrO1w=",
    "zoMdszJwBRHw/dh2HRnO6AMES1Q2k93tZAD9lX+fKwI=",
  ]

  static func excludes(_ original: URL?) -> Bool {
    guard let original, original.host == "upload.wikimedia.org" else { return false }
    let key = original.lastPathComponent.replacingOccurrences(of: " ", with: "_").lowercased()
    return filenames.contains(Data(SHA256.hash(data: Data(key.utf8))).base64EncodedString())
  }
}
