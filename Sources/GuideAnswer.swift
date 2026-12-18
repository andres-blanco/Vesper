import SwiftUI

struct GuideAnswer: View {
  let source: String

  struct Block {
    let marker: String?
    let text: AttributedString
    let spacing: CGFloat
  }

  // Keep the guide's plain-text bullets and Markdown lists aligned the same way.
  var blocks: [Block] {
    var result: [Block] = []
    var paragraphBreak = false
    for raw in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
      var line = raw.trimmingCharacters(in: .whitespaces)
      guard !line.isEmpty else {
        paragraphBreak = true
        continue
      }
      var marker: String?
      var heading = false
      if let match = line.prefixMatch(of: #/([•*+-]|[0-9]{1,3}[.)])\s+/#) {
        marker = match.1.count == 1 ? "•" : String(match.1)
        line.removeSubrange(match.range)
      } else if let match = line.prefixMatch(of: #/\#{1,6}\s+/#) {
        heading = true
        line.removeSubrange(match.range)
      }

      var text =
        (try? AttributedString(
          markdown: line, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(line)
      text.link = nil
      if heading { text.inlinePresentationIntent = .stronglyEmphasized }

      let spacing: CGFloat
      if result.isEmpty {
        spacing = 0
      } else if marker != nil {
        spacing = 8
      } else if paragraphBreak || result.last?.marker != nil || heading {
        spacing = 12
      } else {
        spacing = 3
      }
      result.append(Block(marker: marker, text: text, spacing: spacing))
      paragraphBreak = false
    }
    return result
  }

  var spokenText: String {
    blocks.map { String($0.text.characters) }.joined(separator: "\n")
  }

  var body: some View {
    let paragraphs = blocks
    VStack(alignment: .leading, spacing: 0) {
      ForEach(paragraphs.indices, id: \.self) { index in
        let block = paragraphs[index]
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          if let marker = block.marker {
            Text(marker).foregroundStyle(gold).monospacedDigit().frame(minWidth: 9)
          }
          Text(block.text).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }.padding(.top, block.spacing)
      }
    }
  }
}
