import Foundation

/// The only file in the app that uses the internet: it files flags as GitHub issues.
/// Everything else works in airplane mode (tools/check_offline.py checks this).
enum FlagSender {
    static let repo = "screenersbear/where-was-i-packs"

    /// Files one flag. Returns GitHub's answer: 201 means it was filed, 0 means no connection.
    static func send(_ flag: Flag, token: String) async -> Int {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/issues") else { return 0 }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        let body: [String: Any] = ["title": flag.issueTitle, "body": flag.issueBody, "labels": ["flag", flag.label]]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return 0 }
        return (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    /// The Mac setup puts his flag key in the app's Packs folder at build time (never in the repo).
    /// Move it into the Keychain, so flags can file themselves. A new key from the Mac replaces the old one.
    static func adoptKeyFromSetup() {
        guard let file = Bundle.main.url(forResource: "Packs", withExtension: nil)?.appendingPathComponent("flag-key"),
              let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, key != Keychain.loadString(key: "github-token") else { return }
        Keychain.save(Data(key.utf8), key: "github-token")
    }

    /// Without a token, the flag opens GitHub's new-issue page already filled in.
    static func newIssueURL(_ flag: Flag) -> URL? {
        var parts = URLComponents(string: "https://github.com/\(repo)/issues/new")
        parts?.queryItems = [URLQueryItem(name: "title", value: flag.issueTitle),
                             URLQueryItem(name: "body", value: flag.issueBody),
                             URLQueryItem(name: "labels", value: "flag,\(flag.label)")]
        return parts?.url
    }
}
