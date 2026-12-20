import Foundation

public struct Schedule: Equatable, Sendable {
  public let frequency: String
  public let label: String

  private static let weekdays = [
    "MO": "Mon", "TU": "Tue", "WE": "Wed", "TH": "Thu", "FR": "Fri", "SA": "Sat", "SU": "Sun",
  ]
  private static let units = [
    "MINUTELY": "minute", "HOURLY": "hour", "DAILY": "day", "WEEKLY": "week",
    "MONTHLY": "month", "YEARLY": "year",
  ]

  // Describe only supported rules. Planned dates always come from Codex.
  public static func describe(_ rule: String?) -> Self {
    let custom = Self(frequency: "Custom", label: "Custom schedule")
    guard
      let line = rule?.split(whereSeparator: \.isNewline).first(where: {
        $0.hasPrefix("RRULE:FREQ=") || $0.hasPrefix("FREQ=")
      })
    else { return custom }
    var parts = [String: String]()
    let body = line.hasPrefix("RRULE:") ? line.dropFirst(6) : line
    for field in body.components(separatedBy: ";") {
      let pair = field.components(separatedBy: "=")
      parts[pair[0]] = pair.count > 1 ? pair[1] : ""
    }
    if parts["COUNT"] == "1" { return Self(frequency: "One-time", label: "One-time") }
    if parts["BYSECOND"] == "0" { parts["BYSECOND"] = nil }
    guard Set(parts.keys).isSubset(of: ["FREQ", "INTERVAL", "BYHOUR", "BYMINUTE", "BYDAY"]),
      let freq = parts["FREQ"], let unit = units[freq],
      let count = Double(parts["INTERVAL"] ?? "1").flatMap(Int.init(exactly:)),
      (1...9_007_199_254_740_991).contains(count),
      freq == "WEEKLY" || (parts["BYDAY"] ?? "").isEmpty
    else { return custom }
    if count > 1 || unit == "hour" || unit == "minute" {
      guard ["BYDAY", "BYHOUR", "BYMINUTE"].allSatisfy({ (parts[$0] ?? "").isEmpty })
      else { return custom }
      let text = count == 1 ? "Every \(unit)" : "Every \(count) \(unit)s"
      return Self(frequency: "Interval", label: text)
    }
    let frequency = freq.capitalized
    let days = parts["BYDAY"]?.components(separatedBy: ",") ?? []
    let names = days.compactMap { weekdays[$0] }
    guard days.count == names.count else { return custom }
    let text = names.isEmpty ? frequency : names.joined(separator: ", ")
    guard let hours = parts["BYHOUR"]?.components(separatedBy: ",") else {
      return (parts["BYMINUTE"] ?? "").isEmpty ? Self(frequency: frequency, label: text) : custom
    }
    guard let minute = parts["BYMINUTE"], minute.wholeMatch(of: /[0-5]?[0-9]/) != nil,
      hours.allSatisfy({ $0.wholeMatch(of: /[01]?[0-9]|2[0-3]/) != nil })
    else { return custom }
    let times = hours.map { ("0" + $0).suffix(2) + ":" + ("0" + minute).suffix(2) }
    return Self(frequency: frequency, label: text + " · " + times.joined(separator: ", "))
  }
}
