import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Words answers with Apple's on-device model (iPhone 15 Pro or newer, Apple Intelligence on).
/// Nothing leaves the phone. When the model isn't there, the app uses its plain answer instead.
enum OnDeviceAI {
    static var available: Bool {
        #if canImport(FoundationModels)
        if case .available = SystemLanguageModel.default.availability { return true }
        #endif
        return false
    }

    static func answer(question: String, notes: [Search.Hit], pack: Pack) async -> String? {
        #if canImport(FoundationModels)
        guard available else { return nil }
        let facts = notes.map { "- \($0.title): \($0.text)" }.joined(separator: "\n")
        let rules = """
        You help a player find their way in \(pack.fullTitle). Answer in at most two short sentences, \
        using only the notes. Say where to go and who they will meet. Never say what happens in the story \
        or what anyone says. If the notes don't answer the question, say you don't know.
        """
        do {
            let session = LanguageModelSession(instructions: rules)
            let response = try await session.respond(to: "Notes:\n\(facts)\n\nQuestion: \(question)")
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
