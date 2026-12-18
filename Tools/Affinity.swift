import Foundation
import Vision

let files = try JSONDecoder().decode(
  [[String]].self, from: Data(contentsOf: URL(fileURLWithPath: "Assets/feature.json")))
var prints = [String: VNFeaturePrintObservation]()
for row in files {
  let request = VNGenerateImageFeaturePrintRequest()
  request.imageCropAndScaleOption = .scaleFit
  try VNImageRequestHandler(url: URL(fileURLWithPath: "Assets/\(row[11]).jpg")).perform([request])
  prints[row[0]] = request.results?.first as? VNFeaturePrintObservation
}
var neighbors = [String: [String]]()
for (id, print) in prints {
  var distances = [String: Float]()
  for (key, other) in prints where id != key {
    var d: Float = 0
    try print.computeDistance(&d, to: other)
    distances[key] = d
  }
  neighbors[id] = distances.sorted { $0.value < $1.value }.prefix(10).map(\.key)
}
let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys
try encoder.encode(neighbors).write(to: URL(fileURLWithPath: "Assets/affinity.json"))
