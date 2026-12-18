import SwiftUI

// Opt-in first-run acceptance check. Never send a question for an existing session.
extension Root {
  @MainActor func verifyConnection() {
    guard CommandLine.arguments.contains("--verify-guide"), !guide.hasSignIn,
      let example = lib.feature.first(where: { $0.id == "437153" }),
      !lib.archive.hasConversation(example.id)
    else { return }
    Task { @MainActor in
      func report(_ s: String) {
        print("Vesper check: " + s)
        fflush(stdout)
      }
      let question =
        "How does Moreau use eye contact to create tension here? Point out one other visible detail I might miss. Under 90 words."
      lib.open(example, lib.feature)
      lib.panel = true
      lib.ask = true
      guide.draft = question
      guide.login()
      report("Awaiting sign-in")
      while guide.busy { try? await Task.sleep(for: .milliseconds(350)) }
      guard guide.hasSignIn, !guide.model.isEmpty else {
        report("Sign-in or model discovery incomplete. " + guide.status)
        return
      }
      report("Authorization verified. Model catalog ready.")
      for _ in 0..<100 where lens.loading { try? await Task.sleep(for: .milliseconds(150)) }
      guard lib.active?.id == example.id, lens.canvas?.work?.id == example.id, lens.image != nil,
        guide.draft == question, !guide.answering
      else {
        report("Check stopped because the painting or question changed.")
        return
      }
      guide.ask(question, w: example, lens: lens, library: lib)
      while guide.answering { try? await Task.sleep(for: .milliseconds(350)) }
      if let result = lib.archive.conversations(for: guide.conversationOwner)[example.id]?.last,
        result.question == question
      {
        report("Completed a live image response, \(result.answer.count) characters.")
      } else {
        report("Incomplete response. " + guide.status)
      }
    }
  }
}
