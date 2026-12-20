import Foundation

public struct Labels: Decodable, Sendable {
  public var aliases: [String: String]?
  public var tags: [String: [String]]?
  public var icons: [String: [String]]?

  public init() {}

  public struct Group: Sendable {
    public let project: String
    public let repo: String
    public let source: String
  }

  public func group(paths: [String], threadFolder: String?) -> Group {
    if paths.count > 1 {
      return Group(project: "Multiple folders", repo: "", source: "More than one working folder")
    }
    let explicit = !(paths.first ?? "").isEmpty
    let folder = explicit ? paths.first : threadFolder
    guard let repo = folder?.split(separator: "/").last.map(String.init) else {
      return Group(project: "Unassigned", repo: "", source: "No folder available")
    }
    if let alias = aliases?[repo], !alias.isEmpty {
      return Group(project: alias, repo: "", source: "Local folder alias")
    }
    return Group(
      project: repo, repo: repo, source: explicit ? "Automation folder" : "Conversation folder")
  }

  private static let categories = [
    ("Dependabot", "dependabot"), ("Sentry", "sentry"), ("Issues", #"\bissues?\b"#),
    ("PR & CI", #"\b(prs?|ci|pull requests?)\b"#),
    ("Monitoring", #"\b(monitor|watch|check|track|monitoring|poll)\b"#),
    ("SEO", #"\bseo\b"#), ("Analytics", #"\b(analytics|posthog)\b"#),
    ("Reminders", #"\b(remind|reminder)\b"#), ("Deploys", #"\bdeploy(ment)?s?\b"#),
    ("Audits", #"\baudit(s|ing)?\b"#),
  ]

  public static func workflows(_ name: String) -> [String] {
    // Match Node's ASCII word boundaries and case folding without changing the display name.
    let ascii = String(name.unicodeScalars.map { $0.isASCII ? Character($0) : "!" })
    let result = categories.compactMap { tag, pattern in
      ascii.range(of: pattern, options: [.regularExpression, .caseInsensitive]) == nil ? nil : tag
    }
    return result.isEmpty ? ["Other"] : result
  }
}
