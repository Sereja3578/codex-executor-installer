import Foundation
import CoreFoundation

struct SetupStep {
    let key: String
    let title: String
}

struct SetupProgress {
    static let steps: [SetupStep] = [
        .init(key: "dependencies", title: "Homebrew или необходимые зависимости"),
        .init(key: "python", title: "Python"), .init(key: "codex_cli", title: "Codex CLI"),
        .init(key: "codex_auth", title: "Авторизация Codex CLI"),
        .init(key: "tunnel_client", title: "Поддерживаемый tunnel-client"),
        .init(key: "tunnel_id", title: "Tunnel ID"), .init(key: "keychain", title: "Runtime key в Keychain"),
        .init(key: "runtime", title: "Целостность runtime"), .init(key: "state_profile", title: "State и profile"),
        .init(key: "launch_agent", title: "Регистрация LaunchAgent"), .init(key: "service", title: "Запуск службы"),
        .init(key: "healthz", title: "healthz"), .init(key: "readyz", title: "readyz"),
        .init(key: "remote_transport", title: "MCP через туннель"), .init(key: "initialize", title: "initialize"),
        .init(key: "tools_list", title: "tools/list и схемы"), .init(key: "safe_probe", title: "Безопасный MCP-вызов"),
        .init(key: "chatgpt_workspace", title: "Указанный ChatGPT workspace")
    ]
    let complete: Bool
    let checks: [String: Bool]
    let label: String
    let challenge: String

    static func decode(_ text: String) -> SetupProgress? {
        guard let data = text.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let status = raw["status"] as? String,
              let label = raw["label"] as? String,
              let rawChecks = raw["checks"] as? [String: Any] else { return nil }
        var checks: [String: Bool] = [:]
        for step in steps {
            if let value = rawChecks[step.key] as? NSNumber,
               CFGetTypeID(value) == CFBooleanGetTypeID() { checks[step.key] = value.boolValue }
        }
        let complete = status == "verified" && raw["complete"] as? Bool == true && steps.allSatisfy { checks[$0.key] == true }
        let details = raw["details"] as? [String: Any] ?? [:]
        return SetupProgress(complete: complete, checks: checks,
                             label: status == "verified" && !complete ? "Установка заблокирована: неполное подтверждение" : label,
                             challenge: details["challenge"] as? String ?? "")
    }
}
