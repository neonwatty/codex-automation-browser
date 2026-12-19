import Foundation

struct Automation: Decodable, Identifiable, Hashable {
  let key: String
  let name: String
  let project: String
  let workflows: [String]
  let nextRun: String
  let schedule: String
  let status: String
  let runs: [Run]
  var id: String { key }

  struct Run: Decodable, Identifiable, Hashable {
    let key: String
    let time: String
    let title: String
    let status: String
    var id: String { key }
  }
}
