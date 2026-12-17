import AppKit
import Security
import UniformTypeIdentifiers
import SwiftUI

private let keychainService = "openai-tunnel-client-codex-executor"
private let tunnelPattern = try! NSRegularExpression(pattern: "^tunnel_[A-Za-z0-9_-]{20,100}$")

private struct CommandResult {
    let code: Int32
    let output: String
}

private func command(_ executable: String, _ arguments: [String]) -> CommandResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let output = Pipe()
    process.standardOutput = output
    process.standardError = output
    do {
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return CommandResult(code: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    } catch {
        return CommandResult(code: 127, output: error.localizedDescription)
    }
}

private func firstExecutable(_ paths: [String]) -> String? {
    paths.first { FileManager.default.isExecutableFile(atPath: $0) }
}

private func brewPath() -> String? {
    firstExecutable(["/opt/homebrew/bin/brew", "/usr/local/bin/brew"])
}

private func pythonPath() -> String? {
    ["/usr/bin/python3", "/opt/homebrew/bin/python3.13", "/usr/local/bin/python3.13", "/opt/homebrew/bin/python3", "/usr/local/bin/python3"].first { FileManager.default.isExecutableFile(atPath: $0) && command($0, ["-c", "import sys; assert sys.version_info >= (3,9)"]).code == 0 }
}

private func codexPath() -> String? {
    firstExecutable(["/opt/homebrew/bin/codex", "/usr/local/bin/codex",
                     "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
                     "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex"])
}

private func openInBrowser(_ address: String) {
    guard let url = URL(string: address) else { return }
    NSWorkspace.shared.open(url)
}

private func keychainHasKey() -> Bool {
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: keychainService,
        kSecAttrAccount as String: NSUserName(),
        kSecMatchLimit as String: kSecMatchLimitOne,
        kSecReturnData as String: true
    ]
    var item: CFTypeRef?
    return SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess
}

private func saveKey(_ value: String) -> OSStatus {
    let data = Data(value.utf8)
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: keychainService,
        kSecAttrAccount as String: NSUserName()
    ]
    if keychainHasKey() {
        return SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    }
    var attributes = query
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(attributes as CFDictionary, nil)
}

private func launchTerminalTask(_ lines: [String]) -> Bool {
    let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".codex/applications/codex-executor-installer-runtime_part/temp", isDirectory: true)
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let script = folder.appendingPathComponent("install-dependencies.command")
        let body = "#!/bin/bash\nset -e\n" + lines.joined(separator: "\n") + "\necho 'Installation finished. Return to Codex Executor Installer and choose Check.'\n"
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        return command("/usr/bin/open", ["-a", "Terminal", script.path]).code == 0
    } catch {
        return false
    }
}

struct InstallerView: View {
    @State private var tunnelID = ""
    @State private var runtimeKey = ""
    @State private var status = "Нажмите «Проверить Mac», чтобы начать."
    @State private var busy = false
    @State private var hasBrew = false
    @State private var hasPython = false
    @State private var hasCodex = false
    @State private var hasTunnelClient = false
    @State private var codexSignedIn = false
    @State private var keySaved = false
    @State private var workspace: URL?
    @State private var operatorPolicy: URL?
    @State private var localReady = false
    @State private var chromeManualID = ""
    @State private var chromeRegisteredStoreID: String?
    @State private var chromeDevelopment = false
    @State private var chromeEnabled = false
    @State private var chromeRegistrationDisabled = false
    @State private var chromeStatus = "Chrome выключен по умолчанию."
    @State private var chromeCode: String?
    @State private var safariEnabled = false
    @State private var safariAppInstalled = false
    @State private var safariStatus = "Safari выключен по умолчанию."
    @State private var safariCode: String?
    @State private var safariProfileName = ""
    @State private var safariCodeProfile = ""
    @State private var safariProfiles: [String] = []
    @State private var safariHasUnnamedProfile = false
    @State private var schedulePolicyAvailable = false
    @State private var schedulePolicyEnabled = false
    @State private var scheduleQuotaPercent = "2"
    @State private var scheduleDays = "30"
    @State private var scheduleStatus = "Создание расписаний из чата выключено."

    private var selectedSafariProfile: String {
        safariProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var stateRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/state", isDirectory: true)
    }

    private var hasV1: Bool {
        FileManager.default.fileExists(atPath: stateRoot.appendingPathComponent("codex-executor-v1/installation.json").path)
    }

    private var hasLegacy: Bool {
        FileManager.default.fileExists(atPath: stateRoot.appendingPathComponent("codex-executor/installation.json").path)
    }

    private var resources: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("Executor", isDirectory: true)
    }

    private var validTunnelID: Bool {
        let range = NSRange(tunnelID.startIndex..<tunnelID.endIndex, in: tunnelID)
        return tunnelPattern.firstMatch(in: tunnelID, range: range) != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Codex Executor").font(.largeTitle).bold()
                Text("Установка на этом Mac — без копирования чужих ключей и истории задач.")
                    .foregroundStyle(.secondary)

                GroupBox("1. Подготовка Mac") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Homebrew: \(mark(hasBrew))   Python: \(mark(hasPython))   Codex: \(mark(hasCodex))   Tunnel: \(mark(hasTunnelClient))")
                        Text("Вход в Codex: \(mark(codexSignedIn))")
                        HStack {
                            Button("Проверить Mac", action: checkMac).disabled(busy)
                            Button("Установить недостающее через Homebrew", action: installDependencies)
                                .disabled(busy || (hasBrew && hasPython && hasCodex && hasTunnelClient))
                        }
                        Text("Перед установкой любых пакетов будет отдельное подтверждение. Отказ остановит этот этап.")
                            .font(.caption).foregroundStyle(.secondary)
                        if hasCodex && !codexSignedIn {
                            Button("Открыть вход в Codex", action: openCodexLogin)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                if !hasV1 && !hasLegacy {
                    GroupBox("2. Личный туннель") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Если отдельного туннеля ещё нет, создайте его в OpenAI Platform → Settings → Organization → Tunnels. Укажите организацию и нужный ChatGPT workspace. Для запуска ключу нужны Tunnels Read + Use.")
                            Button("Открыть создание туннеля", action: { openInBrowser("https://platform.openai.com/settings/organization/tunnels") })
                            Text("Скопируйте Tunnel ID в поле ниже. Отдельно создайте runtime API key и вставьте его только в защищённое поле. Пока ID, ключ и workspace не проверены, установка не завершена.")
                            Button("Открыть инструкцию OpenAI", action: {
                                openInBrowser("https://developers.openai.com/api/docs/guides/secure-mcp-tunnels")
                            })
                            TextField("Tunnel ID: tunnel_…", text: $tunnelID)
                                .textFieldStyle(.roundedBorder)
                            SecureField("Runtime key", text: $runtimeKey)
                                .textFieldStyle(.roundedBorder)
                            Text("Ключ в Связке ключей: \(mark(keySaved))")
                            Button("Сохранить ключ в Связке ключей", action: storeRuntimeKey)
                                .disabled(runtimeKey.isEmpty || busy)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                GroupBox("3. Установить и проверить") {
                    VStack(alignment: .leading, spacing: 10) {
                        if !hasV1 {
                            Button(hasLegacy ? "Перейти с 0.5 на v1" : "Установить Executor v1", action: installExecutor)
                                .disabled(busy || !readyToInstall)
                        }
                        HStack {
                            if !hasV1 {
                                Button("Выбрать рабочую папку", action: chooseWorkspace).disabled(busy)
                                Button("Указать политику владельца", action: choosePolicy).disabled(busy)
                            } else {
                                Button("Обновить v1", action: upgradeExecutor).disabled(busy)
                            }
                            Button("Вернуть предыдущую установку", action: restoreExecutor).disabled(busy || !hasV1)
                        }
                        if !hasV1 {
                            Text(workspace?.path ?? "Рабочая папка ещё не выбрана.")
                            Text(operatorPolicy?.path ?? "Политика владельца необязательна для установки. Без неё выполнение задач остаётся закрытым до настройки владельцем.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Button("Проверить службу", action: checkService).disabled(busy || !hasV1)
                        Text("Для работы с защищёнными папками macOS может попросить отдельное разрешение. Полный доступ к диску для обычной установки не нужен.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Открыть настройки доступа к диску", action: {
                            openInBrowser("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
                        })
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("4. Подключить к клиентам") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(localReady ? "Служба на этом Mac отвечает. Подключение в ChatGPT проверяется отдельно." :
                            "Сначала проверьте локальную службу.")
                        Text("В настройках приложений ChatGPT подключите этот же туннель или обновите его инструменты. Откройте карточку Executor в нужном чате и вызовите executor_status.")
                        Button("Открыть ChatGPT", action: {
                            openInBrowser("https://chatgpt.com/")
                        })
                        Button("Подключить профиль в Codex", action: connectCodex).disabled(busy || !hasV1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("5. Использовать мой Chrome · необязательно") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(chromeStatus).accessibilityIdentifier("chromeStatus")
                        Text("Executor читает сайты в неактивных вкладках выбранного профиля. Вход, пароли и CAPTCHA остаются за вами.")
                        Toggle("Использовать распакованное расширение для теста", isOn: $chromeDevelopment)
                            .disabled(busy || chromeEnabled)
                        if chromeDevelopment || chromeStoreID == nil {
                            TextField("ID расширения Chrome", text: $chromeManualID)
                                .disabled(busy || chromeEnabled)
                        }
                        if chromeDevelopment {
                            Text("В выбранном профиле Chrome загрузите распакованную папку, затем скопируйте ID с карточки расширения.")
                                .foregroundStyle(.secondary)
                        } else if chromeStoreID != nil {
                            Text("Установите расширение из Chrome Web Store, затем подключите Chrome и введите код в расширении.")
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            if chromeDevelopment {
                                Button("Показать папку расширения", action: showChromeExtension).disabled(busy || !hasV1)
                                Button("Открыть расширения Chrome", action: { openChrome("chrome://extensions") })
                                    .disabled(busy)
                            } else {
                                Button("Открыть Chrome Web Store", action: openChromeStore)
                                    .disabled(busy || !validChromeID)
                            }
                            Button("Проверить связь", action: { chromeAction("status") }).disabled(busy || !hasV1)
                        }
                        HStack {
                            Button("Подключить Chrome", action: enableChrome)
                                .disabled(busy || chromeEnabled || !hasV1 || !validChromeID)
                            Button("Получить код привязки", action: { chromeAction("pair") })
                                .disabled(busy || !chromeEnabled)
                            Button("Отозвать привязку", action: revokeChrome).disabled(busy || !chromeEnabled)
                            Button("Отключить", action: { chromeAction("disable") }).disabled(busy || !chromeEnabled)
                            if chromeRegistrationDisabled {
                                Button("Сбросить регистрацию", action: resetChromeRegistration).disabled(busy)
                            }
                        }
                        if let chromeCode {
                            Text("Введите код в окне расширения Chrome. Он действует две минуты.")
                            Text(chromeCode).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                                .accessibilityIdentifier("chromePairingCode")
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                safariSetup
                scheduleSetup

                Text(status).font(.callout).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).background(.quaternary.opacity(0.4)).cornerRadius(8)
            }.padding(24)
        }.frame(minWidth: 690, minHeight: 650)
        .onAppear {
            keySaved = keychainHasKey()
            refreshChromeStatus()
            safariAppInstalled = FileManager.default.fileExists(atPath: safariApp.path)
            if hasV1 { safariAction("status", background: true) }
            if hasV1 { scheduleAction("status", background: true) }
            checkMac()
        }
    }

    private var readyToInstall: Bool {
        workspace != nil && hasPython && hasCodex && hasTunnelClient && codexSignedIn &&
            (hasLegacy || (keySaved && validTunnelID))
    }

    private func mark(_ value: Bool) -> String { value ? "✓" : "—" }

    private func checkMac() {
        busy = true
        status = "Проверяю установленные компоненты…"
        DispatchQueue.global(qos: .userInitiated).async {
            let brew = brewPath() != nil
            let python = pythonPath()
            let codex = codexPath()
            let tunnel: Bool
            if let python, let source = resources {
                tunnel = command(python, ["-B", pinnedResolver(source), "resolve", "--consumer", "executor"]).code == 0
            } else {
                tunnel = false
            }
            let signedIn = codex.map { command($0, ["login", "status"]).code == 0 } ?? false
            DispatchQueue.main.async {
                hasBrew = brew
                hasPython = python != nil
                hasCodex = codex != nil
                hasTunnelClient = tunnel
                codexSignedIn = signedIn
                keySaved = keychainHasKey()
                if python != nil && codex != nil && tunnel && signedIn {
                    status = hasV1 || hasLegacy
                        ? "Mac подготовлен. Обновление использует действующий туннель и сохраняет его ключ."
                        : "Mac подготовлен. Укажите отдельный туннель, сохраните ключ и выберите рабочую папку."
                } else {
                    status = "Есть недостающие компоненты или требуется вход в Codex. Установите их и повторите проверку."
                }
                busy = false
            }
        }
    }

    private func confirm(_ title: String, _ explanation: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = explanation
        alert.addButton(withTitle: "Продолжить")
        alert.addButton(withTitle: "Отмена")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func pinnedResolver(_ source: URL) -> String {
        source.appendingPathComponent("install/tunnel-client-local/tunnel_dependency.py").path
    }

    private func installDependencies() {
        let needsBrew = !hasBrew
        let needsPython = !hasPython
        let needsCodex = !hasCodex
        let needsTunnel = !hasTunnelClient
        let list = [needsBrew ? "Homebrew" : nil, needsPython ? "Python" : nil,
                    needsCodex ? "Codex CLI" : nil, needsTunnel ? "tunnel-client" : nil]
            .compactMap { $0 }.joined(separator: ", ")
        guard confirm("Установить: \(list)?", "Откроется Terminal с официальными командами установки. macOS может запросить пароль администратора. Без этих компонентов установка Executor не продолжится.") else {
            status = "Установка компонентов отменена. Продолжение заблокировано."
            return
        }
        var lines: [String] = []
        if needsBrew {
            lines.append("/bin/bash -c \"$(/usr/bin/curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"")
        }
        lines.append("BREW=$(command -v brew || true)")
        lines.append("if [ -z \"$BREW\" ]; then BREW=/opt/homebrew/bin/brew; fi")
        lines.append("if [ ! -x \"$BREW\" ]; then BREW=/usr/local/bin/brew; fi")
        lines.append("if [ ! -x \"$BREW\" ]; then echo 'Homebrew installation failed'; exit 1; fi")
        if needsPython { lines.append("\"$BREW\" install python@3.13") }
        if needsTunnel, let source = resources {
            let resolver = "'" + pinnedResolver(source).replacingOccurrences(of: "'", with: "'\\''") + "'"
            lines.append("export PATH=\"$(dirname \"$BREW\"):$PATH\"")
            lines.append("\"$BREW\" install gh go")
            lines.append("gh auth status --hostname github.com || gh auth login --hostname github.com")
            lines.append("python3 -B \(resolver) resolve --consumer executor --allow-network")
        }
        if needsCodex { lines.append("\"$BREW\" install --cask codex") }
        status = launchTerminalTask(lines)
            ? "Команды открыты в Terminal. После их завершения нажмите «Проверить Mac»."
            : "Не удалось открыть Terminal; установка не продолжена."
    }

    private func openCodexLogin() {
        guard let codex = codexPath() else { return }
        guard confirm("Войти в Codex?", "Откроется Terminal для входа в ваш аккаунт. Данные входа не проходят через установщик.") else { return }
        status = launchTerminalTask(["\"\(codex)\" login"])
            ? "После входа нажмите «Проверить Mac»."
            : "Не удалось открыть окно входа."
    }

    private func storeRuntimeKey() {
        guard confirm("Сохранить ключ?", "Ключ будет храниться только в Связке ключей этого Mac. Установщик не добавит его в файлы проекта.") else { return }
        let result = saveKey(runtimeKey.trimmingCharacters(in: .whitespacesAndNewlines))
        if result == errSecSuccess {
            runtimeKey = ""
            keySaved = true
            status = "Ключ сохранён в Связке ключей."
        } else {
            status = "Связка ключей не приняла ключ (код \(result)). Установка остановлена."
        }
    }

    private func chooseWorkspace() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Выбрать"
        if panel.runModal() == .OK { workspace = panel.url?.resolvingSymlinksInPath() }
    }

    private func choosePolicy() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.prompt = "Выбрать"
        if panel.runModal() == .OK { operatorPolicy = panel.url?.resolvingSymlinksInPath() }
    }

    private func installExecutor() {
        guard let workspace, let codex = codexPath() else { return }
        var options = ["--workspace", workspace.path, "--codex-cli", codex]
        if !hasLegacy { options += ["--fresh", "--tunnel-id", tunnelID] }
        if let operatorPolicy { options += ["--setup-policy", operatorPolicy.path] }
        runTransaction(preflight: ["plan-v1"] + options, apply: ["apply-v1"] + options,
            title: hasLegacy ? "Перейти на Executor v1?" : "Установить Executor v1?",
            explanation: hasLegacy
                ? "Установщик проверит прежнюю службу, сохранит историю и переключит существующий туннель. Активные задания блокируют переход."
                : "Установщик создаст службу этого пользователя и подключит указанный туннель.")
    }

    private func upgradeExecutor() {
        runTransaction(preflight: ["update-v1", "--plan"], apply: ["update-v1"],
            title: "Обновить Executor v1?",
            explanation: "Установщик сохранит установленный пакет для отката. Настройки, история и туннель сохраняются.")
    }

    private func restoreExecutor() {
        let panel = NSOpenPanel()
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            ".codex/mcp-servers/codex-executor-runtime_part/backups", isDirectory: true)
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Выбрать резервную копию"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let action: [String]
        if folder.lastPathComponent.hasPrefix("v1-update-") {
            action = ["update-v1", "--restore", folder.path]
        } else if folder.lastPathComponent.hasPrefix("v1-switch-") {
            action = ["rollback-v1", "--transaction", folder.path]
        } else {
            status = "Выберите папку транзакции обновления или перехода v1."
            return
        }
        runTransaction(preflight: action + ["--plan"], apply: action,
            title: "Вернуть предыдущую установку?",
            explanation: "Будет использована выбранная проверенная резервная копия. История заданий сохранится.")
    }

    private func connectCodex() {
        runTransaction(preflight: ["connect-codex-v1", "--plan"], apply: ["connect-codex-v1"],
            title: "Подключить Executor в Codex?",
            explanation: "Установщик создаст выделенный профиль codex-executor. Обычный профиль Codex сохранится.",
            success: "Выделенный профиль Codex подключён. Откройте Codex с профилем codex-executor и проверьте список инструментов.")
    }

    private var chromeStoreID: String? {
        chromeRegisteredStoreID ??
            Bundle.main.object(forInfoDictionaryKey: "ExecutorChromeExtensionID") as? String
    }

    private var chromeExtensionID: String {
        chromeDevelopment ? chromeManualID : chromeStoreID ?? chromeManualID
    }

    private var validChromeID: Bool {
        chromeExtensionID.range(of: "^[a-p]{32}$", options: .regularExpression) != nil
    }

    private func openChrome(_ address: String) {
        guard let chrome = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome"),
              let url = URL(string: address) else {
            chromeStatus = "Google Chrome не найден."
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: chrome, configuration: .init()) { _, error in
            if let error { DispatchQueue.main.async { chromeStatus = error.localizedDescription } }
        }
    }

    private func openChromeStore() {
        guard validChromeID else { return }
        openChrome("https://chromewebstore.google.com/detail/\(chromeExtensionID)")
    }

    private func showChromeExtension() {
        let extensionFolder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            ".codex/mcp-servers/codex-executor-runtime_part/v1/executor/chrome-extension", isDirectory: true)
        guard FileManager.default.fileExists(atPath: extensionFolder.appendingPathComponent("manifest.json").path) else {
            chromeStatus = "Сначала обновите установленный Executor."
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([extensionFolder])
    }

    private func enableChrome() {
        guard validChromeID, confirm("Подключить Chrome к Executor?",
            "Установщик зарегистрирует локальный мост для указанного расширения. После привязки Executor сможет читать сайты в выбранном профиле.") else { return }
        chromeAction("enable", args: ["--extension-id", chromeExtensionID,
                                      "--distribution", chromeDevelopment ? "development" : "store"])
    }

    private func revokeChrome() {
        guard confirm("Отозвать доступ к профилю Chrome?",
                      "Для следующего подключения понадобится новый код.") else { return }
        chromeAction("revoke")
    }

    private func resetChromeRegistration() {
        guard confirm("Сбросить регистрацию Chrome?",
                      "Сначала отзовите прежнюю привязку и отключите Chrome. После сброса можно подключить другую сборку и привязать профиль заново.") else { return }
        chromeAction("reset-registration")
    }

    private func refreshChromeStatus() {
        guard hasV1 else { return }
        chromeAction("status", background: true)
    }

    private func chromeAction(_ action: String, args: [String] = [], background: Bool = false) {
        guard let python = pythonPath(), let source = resources else { return }
        if !background { busy = true }
        if action != "status" { chromeCode = nil }
        DispatchQueue.global(qos: .userInitiated).async {
            let script = source.appendingPathComponent("install/portable.py")
            let response = command(python, ["-B", script.path, "chrome-v1", action] + args)
            let data = response.output.data(using: .utf8).flatMap {
                (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any]
            }
            DispatchQueue.main.async {
                if !background { busy = false }
                guard response.code == 0, let data else {
                    chromeStatus = "Не удалось настроить Chrome: \(response.output.prefix(500))"
                    return
                }
                if let enabled = data["enabled"] as? Bool { chromeEnabled = enabled }
                if let phase = data["phase"] as? String { chromeRegistrationDisabled = phase == "disabled" }
                if action == "reset-registration", data["phase"] as? String == "not_configured" {
                    chromeDevelopment = false
                    chromeManualID = ""
                    chromeRegisteredStoreID = nil
                }
                if let url = data["store_url"] as? String, let parsed = URL(string: url) {
                    chromeRegisteredStoreID = parsed.lastPathComponent
                }
                if let code = data["code"] as? String {
                    chromeCode = code
                    DispatchQueue.main.asyncAfter(deadline: .now() + 120) {
                        if chromeCode == code { chromeCode = nil }
                    }
                    return
                }
                let statuses = [
                    "not_configured": "Chrome выключен по умолчанию.",
                    "disabled": "Chrome отключён.",
                    "invalid_configuration": "Локальную настройку Chrome не удалось прочитать.",
                    "pairing_required": "Мост запущен. Получите код и введите его в расширении.",
                    "browser_offline": "Профиль привязан. Откройте Chrome в этом профиле.",
                    "browser_connected": "Chrome подключён к мосту. Выполнение задания проверяется отдельно.",
                    "bridge_busy": "Мост занят текущим чтением.",
                    "bridge_unavailable": "Локальный мост не отвечает.",
                    "REVOKED": "Привязка отозвана.",
                    "ALREADY_PAIRED": "Профиль уже привязан. Чтобы сменить его, сначала отзовите привязку.",
                ]
                chromeStatus = statuses[(data["phase"] ?? data["status"]) as? String ?? ""] ??
                    "Не удалось определить состояние Chrome."
            }
        }
    }

    private var safariApp: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            ".codex/mcp-servers/codex-executor-runtime_part/safari-companion/ExecutorSafari.app", isDirectory: true)
    }

    private var safariTeam: String? {
        Bundle.main.object(forInfoDictionaryKey: "ExecutorSafariTeamID") as? String
    }

    private var safariBundled: URL? {
        guard let resource = Bundle.main.resourceURL?.appendingPathComponent("ExecutorSafari.app"),
              FileManager.default.fileExists(atPath: resource.path) else { return nil }
        return resource
    }

    private var safariSetup: some View {
        GroupBox("6. Использовать мой Safari · необязательно") {
            VStack(alignment: .leading, spacing: 8) {
                Text(safariStatus).accessibilityIdentifier("safariStatus")
                if safariBundled == nil {
                    Text("В этой сборке нет подписанного приложения для Safari.")
                        .foregroundStyle(.secondary)
                }
                Text("Откройте приложение расширения и включите его в настройках Safari для каждого нужного профиля. Разрешения на сайты выдаются в Safari.")
                HStack {
                    Button("Установить приложение", action: installSafari)
                        .disabled(busy || !hasV1 || safariEnabled || safariBundled == nil || safariTeam == nil)
                    Button("Открыть приложение", action: openSafariApp)
                        .disabled(busy || !safariAppInstalled)
                    Button("Проверить связь", action: { safariAction("status") })
                        .disabled(busy || !hasV1)
                }
                HStack {
                    Button("Подключить Safari", action: enableSafari)
                        .disabled(busy || !hasV1 || safariEnabled || !safariAppInstalled || safariTeam == nil)
                    Button("Отключить", action: { safariAction("disable") })
                        .disabled(busy || !safariEnabled)
                }
                if safariEnabled {
                    if !safariProfiles.isEmpty {
                        Text("Подключённые профили — " + safariProfiles.joined(separator: ", "))
                            .accessibilityIdentifier("safariPairedProfiles")
                    }
                    TextField("Имя профиля Safari", text: $safariProfileName)
                        .accessibilityIdentifier("safariProfileName")
                    HStack {
                        Button("Получить код", action: { safariAction("pair", args: ["--profile", selectedSafariProfile]) })
                            .disabled(busy || selectedSafariProfile.isEmpty)
                        Button("Отозвать доступ", action: revokeSafari)
                            .disabled(busy || !safariProfiles.contains(selectedSafariProfile))
                    }
                    if safariHasUnnamedProfile {
                        Button("Дать имя прежнему профилю", action: nameExistingSafariProfile)
                            .disabled(busy || selectedSafariProfile.isEmpty)
                    }
                }
                if let safariCode {
                    Text("Введите код в расширении в окне профиля \(safariCodeProfile). Он действует две минуты.")
                    Text(safariCode).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                        .accessibilityIdentifier("safariPairingCode")
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func installSafari() {
        guard let team = safariTeam, let source = safariBundled else { return }
        safariAction("install-app", args: ["--team-id", team, "--companion", source.path])
    }

    private func openSafariApp() {
        NSWorkspace.shared.openApplication(at: safariApp, configuration: .init()) { _, error in
            if let error { DispatchQueue.main.async { safariStatus = error.localizedDescription } }
        }
    }

    private func enableSafari() {
        guard let team = safariTeam, confirm("Подключить Safari к Executor?",
            "После привязки Executor сможет читать сайты в фоне в выбранном профиле. Вход и проверки выполняются вами в Safari.") else { return }
        safariAction("enable", args: ["--team-id", team])
    }

    private func nameExistingSafariProfile() {
        let name = selectedSafariProfile
        guard !name.isEmpty, confirm("Имя прежнего профиля — \(name)?",
                                    "Укажите имя профиля, который уже подключён к Executor.") else { return }
        safariAction("name-existing", args: ["--profile", name])
    }

    private func revokeSafari() {
        let name = selectedSafariProfile
        guard safariProfiles.contains(name), confirm("Отозвать доступ к профилю \(name)?",
                      "Для следующего подключения понадобится новый код.") else { return }
        safariAction("revoke", args: ["--profile", name])
    }

    private var scheduleLimits: (basisPoints: Int, days: Int)? {
        let text = scheduleQuotaPercent.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let percent = Double(text), (0.01...100).contains(percent),
              let days = Int(scheduleDays.trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...365).contains(days) else { return nil }
        let scaled = percent * 100
        guard abs(scaled - scaled.rounded()) < 0.000001 else { return nil }
        return (Int(scaled.rounded()), days)
    }

    private var scheduleSetup: some View {
        GroupBox("7. Расписания из ChatGPT · необязательно") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Задайте предел квоты на одно поручение и срок, на который можно планировать. Конкретное расписание подтверждается в чате.")
                HStack {
                    TextField("Квота одного поручения, %", text: $scheduleQuotaPercent)
                    TextField("Горизонт, дней", text: $scheduleDays)
                }.disabled(busy || !schedulePolicyAvailable)
                Text(scheduleStatus).font(.callout).textSelection(.enabled)
                HStack {
                    Button(schedulePolicyEnabled ? "Сохранить пределы" : "Разрешить расписания", action: enableSchedules)
                        .disabled(busy || !schedulePolicyAvailable || scheduleLimits == nil)
                    Button("Отключить", action: disableSchedules)
                        .disabled(busy || !schedulePolicyAvailable || !schedulePolicyEnabled)
                    Button("Проверить", action: { scheduleAction("status") }).disabled(busy || !hasV1)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func enableSchedules() {
        guard let limits = scheduleLimits,
              confirm("Разрешить создание расписаний из ChatGPT?",
                      "Предел — \(scheduleQuotaPercent)% недельной квоты на поручение. Горизонт — \(limits.days) дней. Изменение пределов потребует заново подтвердить ранее выданные разрешения из чата.") else { return }
        scheduleAction("enable", args: ["--max-weekly-budget-bp", String(limits.basisPoints),
                                        "--max-duration-days", String(limits.days)])
    }

    private func disableSchedules() {
        guard confirm("Отключить расписания из ChatGPT?",
                      "Сохранённые в чате разрешения перестанут действовать для будущих запусков. Расписания, заданные владельцем в отдельном файле, продолжат работать.") else { return }
        scheduleAction("disable")
    }

    private func scheduleAction(_ action: String, args: [String] = [], background: Bool = false) {
        guard let python = pythonPath(), let source = resources else { return }
        if !background { busy = true }
        DispatchQueue.global(qos: .userInitiated).async {
            let script = source.appendingPathComponent("install/portable.py")
            let response = command(python, ["-B", script.path, "schedule-v1", action] + args)
            let data = response.output.data(using: .utf8).flatMap {
                (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any]
            }
            DispatchQueue.main.async {
                if !background { busy = false }
                guard response.code == 0, let data else {
                    scheduleStatus = "Не удалось проверить расписания. \(response.output.prefix(300))"
                    return
                }
                schedulePolicyAvailable = data["available"] as? Bool ?? false
                let bounds = data["bounds"] as? [String: Int]
                schedulePolicyEnabled = bounds != nil
                if let bounds, let quota = bounds["max_weekly_budget_bp"], let days = bounds["max_duration_days"] {
                    scheduleQuotaPercent = NumberFormatter.localizedString(from: NSNumber(value: Double(quota) / 100), number: .decimal)
                    scheduleDays = String(days)
                    scheduleStatus = "Создание расписаний разрешено. Обновите инструменты Codex Executor в ChatGPT."
                } else if schedulePolicyAvailable {
                    scheduleStatus = "Создание расписаний из чата выключено."
                } else {
                    scheduleStatus = "Сначала завершите настройку Executor и проверку квоты аккаунта."
                }
            }
        }
    }

    private func safariAction(_ action: String, args: [String] = [], background: Bool = false) {
        guard let python = pythonPath(), let source = resources else { return }
        if !background { busy = true }
        if action != "status" { safariCode = nil }
        DispatchQueue.global(qos: .userInitiated).async {
            let script = source.appendingPathComponent("install/portable.py")
            let response = command(python, ["-B", script.path, "safari-v1", action] + args)
            let data = response.output.data(using: .utf8).flatMap {
                (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any]
            }
            let update = data?["status"] as? String
            let refreshedProfiles: [[String: Any]]?
            if update == "REVOKED" || update == "PROFILE_NAMED" {
                let result = command(python, ["-B", script.path, "safari-v1", "status"])
                refreshedProfiles = result.output.data(using: .utf8).flatMap {
                    (try? JSONSerialization.jsonObject(with: $0) as? [String: Any])?["profiles"] as? [[String: Any]]
                }
            } else {
                refreshedProfiles = data?["profiles"] as? [[String: Any]]
            }
            DispatchQueue.main.async {
                if !background { busy = false }
                guard response.code == 0, let data else {
                    safariStatus = "Не удалось настроить Safari. " + response.output.prefix(500)
                    return
                }
                if let enabled = data["enabled"] as? Bool {
                    safariEnabled = enabled
                    if !enabled {
                        safariProfiles = []
                        safariHasUnnamedProfile = false
                    }
                }
                if let refreshedProfiles {
                    safariProfiles = refreshedProfiles.compactMap { $0["profile"] as? String }
                    safariHasUnnamedProfile = refreshedProfiles.contains { $0["profile"] is NSNull }
                }
                safariAppInstalled = FileManager.default.fileExists(atPath: safariApp.path)
                if let code = data["code"] as? String {
                    safariCode = code
                    safariCodeProfile = args.last ?? ""
                    DispatchQueue.main.asyncAfter(deadline: .now() + 120) {
                        if safariCode == code { safariCode = nil }
                    }
                    return
                }
                let statuses = [
                    "not_configured": "Safari выключен по умолчанию.",
                    "disabled": "Safari отключён.",
                    "invalid_configuration": "Локальную настройку Safari не удалось прочитать.",
                    "pairing_required": "Мост запущен. Получите код и введите его в расширении.",
                    "browser_offline": "Профиль привязан. Расширение пока не ответило.",
                    "browser_connected": "Мост получил ответ от расширения Safari.",
                    "bridge_unavailable": "Локальный мост Safari не отвечает.",
                    "COMPANION_INSTALLED": "Приложение установлено. Откройте его, чтобы настроить расширение.",
                    "REVOKED": "Привязка отозвана.",
                    "ALREADY_PAIRED": "Этот профиль уже подключён.",
                    "PROFILE_NAMED": "Имя профиля сохранено.",
                    "PROFILE_NOT_PAIRED": "Подключение профиля не найдено.",
                    "PROFILE_REQUIRED": "Выберите профиль Safari.",
                ]
                safariStatus = statuses[(data["phase"] ?? data["status"]) as? String ?? ""] ??
                    "Не удалось определить состояние Safari."
            }
        }
    }

    private func runTransaction(preflight: [String], apply: [String], title: String,
                                explanation: String, success: String = "Операция выполнена. Проверьте локальную службу и рабочий чат.") {
        guard let python = pythonPath(), let source = resources else { return }
        let script = source.appendingPathComponent("install/portable.py").path
        guard confirm(title, explanation) else { return }
        busy = true
        status = "Проверяю условия операции…"
        DispatchQueue.global(qos: .userInitiated).async {
            let plan = command(python, ["-B", script] + preflight)
            guard plan.code == 0 else {
                DispatchQueue.main.async {
                    status = "Операция заблокирована: \(plan.output.prefix(1000))"
                    busy = false
                }
                return
            }
            let result = command(python, ["-B", script] + apply)
            DispatchQueue.main.async {
                localReady = false
                status = result.code == 0 ? success :
                    "Операция не завершена (код \(result.code)): \(result.output.prefix(1000))"
                busy = false
            }
        }
    }

    private func checkService() {
        guard let python = pythonPath(), let source = resources else { return }
        let script = """
        import json, sys
        from pathlib import Path
        sys.path.insert(0, sys.argv[1])
        from install.transaction_v1 import probe
        location = Path.home() / ".codex/state/codex-executor-v1/installation.json"
        probe(json.loads(location.read_text(encoding="utf-8")), timeout=5)
        """
        busy = true
        status = "Проверяю локальный MCP и состояние туннеля…"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = command(python, ["-I", "-B", "-c", script, source.path])
            DispatchQueue.main.async {
                localReady = result.code == 0
                status = localReady ? "Локальный MCP и туннель готовы. Проверьте вызов из ChatGPT." :
                    "Локальная проверка не прошла: \(result.output.suffix(1000))"
                busy = false
            }
        }
    }

}

@main
struct CodexExecutorInstaller: App {
    var body: some Scene {
        WindowGroup { InstallerView() }
    }
}
