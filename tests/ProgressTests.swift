import Foundation

@main struct ProgressTests {
    static func main() throws {
        var checks = Dictionary(uniqueKeysWithValues: SetupProgress.steps.map { ($0.key, true) })
        func decode(_ checks: [String: Bool], _ status: String = "verified") throws -> SetupProgress {
            let data = try JSONSerialization.data(withJSONObject: ["status": status, "label": "test", "complete": true, "checks": checks])
            return SetupProgress.decode(String(decoding: data, as: UTF8.self))!
        }
        precondition(SetupProgress.steps.count == 18)
        let complete = try decode(checks); precondition(complete.complete)
        for step in SetupProgress.steps {
            checks[step.key] = false
            let incomplete = try decode(checks); precondition(!incomplete.complete)
            checks[step.key] = true
        }
        let pending = try decode(checks, "user_action_required"); precondition(!pending.complete)
        precondition(SetupProgress.decode("not json") == nil)
        print("PASS: 18 gates, incomplete/false success, malformed report")
    }
}
