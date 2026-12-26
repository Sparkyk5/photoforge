import Foundation
import SwiftUI
import CryptoKit
import AppKit
import Darwin

enum SetupStep: Int, CaseIterable {
    case welcome = 0, license, key, install, finish, profile

    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .license: return "License"
        case .key: return "License Key"
        case .install: return "Install"
        case .finish: return "Finish"
        case .profile: return "My License"
        }
    }
}

enum ProductID: String, CaseIterable, Codable {
    case bundle, lightcraft, photocraft

    var title: String {
        switch self {
        case .bundle: return "PhotoForge Bundle"
        case .lightcraft: return "LightCraft"
        case .photocraft: return "PhotoCraft"
        }
    }

    var detail: String {
        switch self {
        case .bundle: return "LightCraft + PhotoCraft"
        case .lightcraft: return "Photo library and RAW developer"
        case .photocraft: return "Layered image editor"
        }
    }

    var appIDs: [String] {
        switch self {
        case .bundle: return ["LightCraft", "PhotoCraft"]
        case .lightcraft: return ["LightCraft"]
        case .photocraft: return ["PhotoCraft"]
        }
    }

    /// First three characters of this product's license codes. Used for masked display only.
    var codePrefix: String {
        switch self {
        case .bundle: return "LPB"
        case .lightcraft: return "LTC"
        case .photocraft: return "PTC"
        }
    }

    /// Free space needed in Applications: the apps plus a small safety margin.
    var requiredInstallBytes: Int64 {
        switch self {
        case .bundle: return 2_500_000_000
        case .lightcraft, .photocraft: return 1_200_000_000
        }
    }
}

struct BundleApp: Identifiable {
    let id: String
    let version: String
    let dmgFile: String
    let iconName: String
    let sizeText: String

    var name: String { id }
    var appPath: String { "/Applications/\(id).app" }
}

let bundleApps: [BundleApp] = [
    BundleApp(id: "LightCraft", version: "0.23.0", dmgFile: "lightcraft.dmg", iconName: "LightCraft", sizeText: "About 845 MB"),
    BundleApp(id: "PhotoCraft", version: "0.24.6", dmgFile: "photocraft.dmg", iconName: "PhotoCraft", sizeText: "About 880 MB")
]

enum InstallerInfo {
    static let version = "1.2.1"
}

enum AppStage {
    case waiting, mounting, copying, done, kept, failed

    var label: String {
        switch self {
        case .waiting: return "Waiting"
        case .mounting: return "Opening the disk image…"
        case .copying: return "Copying to Applications…"
        case .done: return "Installed in Applications"
        case .kept: return "Newer version already installed. Kept it."
        case .failed: return "Failed"
        }
    }
}

enum LicenseState {
    case idle
    case previouslyActivated(ActivationRecord)
    case activated(ActivationRecord)
}

enum InstallState {
    case ready
    case running
    case done
    case failed(String)
}

struct ActivationRecord: Codable {
    let licenseFingerprint: String
    let deviceID: String
    let activatedAt: Date
    let installerVersion: String
    let product: String
    let userName: String?
    let accountName: String?
    /// Prefix and last four characters only, for example LPB-••••-••••-••••-Z3DX.
    let maskedCode: String?
}

// MARK: - Device

enum DeviceInfo {

    static func rawUUID() -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/ioreg")
        task.arguments = ["-rd1", "-c", "IOPlatformExpertDevice"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return fallback()
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        for line in text.components(separatedBy: "\n") where line.contains("IOPlatformUUID") {
            let parts = line.components(separatedBy: "\"")
            if parts.count >= 4 && !parts[3].isEmpty {
                return parts[3]
            }
        }
        return fallback()
    }

    private static func fallback() -> String {
        let name = Host.current().localizedName ?? "mac"
        var model = "unknown"
        var size = 0
        _ = sysctlbyname("hw.model", nil, &size, nil, 0)
        if size > 0 {
            var buffer = [CChar](repeating: 0, count: size)
            if sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 {
                model = String(cString: buffer)
            }
        }
        return name + "|" + model
    }

    static func shortID() -> String {
        let digest = SHA256.hash(data: Data(("photoforge-device|" + rawUUID()).utf8))
        let hex = digest.map { String(format: "%02X", $0) }.joined()
        let chars = Array(hex.prefix(16))
        func group(_ start: Int) -> String { String(chars[start..<(start + 4)]) }
        return "\(group(0))-\(group(4))-\(group(8))-\(group(12))"
    }

    static func machineName() -> String {
        return Host.current().localizedName ?? "This Mac"
    }

    static func fullUserName() -> String {
        let name = NSFullUserName().trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? NSUserName() : name
    }

    static func accountName() -> String {
        return NSUserName()
    }

    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Activation storage

enum ActivationStore {

    static var directoryURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("PhotoForge", isDirectory: true)
    }

    static var fileURL: URL {
        return directoryURL.appendingPathComponent("activation.json")
    }

    static func load() -> ActivationRecord? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(ActivationRecord.self, from: data)
    }

    @discardableResult
    static func save(_ record: ActivationRecord) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(record)
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Installer model

final class InstallerModel: ObservableObject {

    @Published var step: SetupStep = .welcome
    @Published var agreed: Bool = false
    @Published var licenseInput: String = ""
    @Published var licenseError: String?
    @Published var licenseState: LicenseState = .idle
    @Published var selectedProduct: ProductID = .bundle
    @Published var profileReturnStep: SetupStep?
    @Published private(set) var openedActivated: Bool = false
    @Published var isChecking: Bool = false
    @Published var deviceID: String = DeviceInfo.shortID()
    @Published var stage: [String: AppStage] = [:]
    @Published var progress: Double = 0
    @Published var installState: InstallState = .ready
    @Published var installMessage: String?
    @Published var launchLightCraft: Bool = true
    @Published var launchPhotoCraft: Bool = true
    @Published var desktopLightCraft: Bool = false
    @Published var desktopPhotoCraft: Bool = false

    private var progressTimer: Timer?
    private var pendingError: String?

    init() {
        for app in bundleApps {
            stage[app.id] = .waiting
        }
        if let record = ActivationStore.load(),
           let product = ProductID(rawValue: record.product),
           record.licenseFingerprint == LicenseConfig.hash(for: product) {
            selectedProduct = product
            licenseState = .previouslyActivated(record)
            step = .profile
            openedActivated = true
        }
    }

    var isActivated: Bool {
        switch licenseState {
        case .activated, .previouslyActivated: return true
        case .idle: return false
        }
    }

    /// Steps shown in the sidebar. An already-activated Mac starts on My License.
    var visibleSteps: [SetupStep] {
        if openedActivated { return [.profile, .install, .finish] }
        if isActivated { return [.welcome, .license, .key, .profile, .install, .finish] }
        return [.welcome, .license, .key, .install, .finish]
    }

    /// True when every app for the purchased product is already in Applications.
    var allPurchasedAppsInstalled: Bool {
        appsForProduct.allSatisfy { FileManager.default.fileExists(atPath: $0.appPath) }
    }

    func openProfile(from step: SetupStep?) {
        profileReturnStep = step
        self.step = .profile
    }

    /// The apps the chosen product installs.
    var appsForProduct: [BundleApp] {
        bundleApps.filter { selectedProduct.appIDs.contains($0.id) }
    }

    /// "LightCraft", "PhotoCraft", or "LightCraft and PhotoCraft".
    var appNamesText: String {
        let names = appsForProduct.map { $0.name }
        if names.count <= 1 { return names.first ?? "the app" }
        return names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
    }

    /// "LightCraft 0.23.0 and PhotoCraft 0.24.6"
    var versionListText: String {
        let items = appsForProduct.map { "\($0.name) \($0.version)" }
        if items.count <= 1 { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + (items.last ?? "")
    }

    // MARK: License code

    static func normalize(_ code: String) -> String {
        var out = ""
        for character in code.uppercased() {
            if (character >= "A" && character <= "Z") || (character >= "0" && character <= "9") {
                out.append(character)
            }
        }
        return out
    }

    /// Formats a code as PREFIX-XXXX-XXXX-XXXX-XXXX: the first three letters, then groups of four.
    static func groupedCode(_ raw: String) -> String {
        let normalized = String(normalize(raw).prefix(20))
        guard normalized.count > 3 else { return normalized }
        let prefix = String(normalized.prefix(3))
        let rest = String(normalized.dropFirst(3))
        var groups: [String] = [prefix]
        var index = rest.startIndex
        while index < rest.endIndex {
            let end = rest.index(index, offsetBy: 4, limitedBy: rest.endIndex) ?? rest.endIndex
            groups.append(String(rest[index..<end]))
            index = end
        }
        return groups.joined(separator: "-")
    }

    /// Called as the user types: uppercases, drops bad characters, adds dashes.
    func setLicenseInput(_ raw: String) {
        let formatted = Self.groupedCode(raw)
        if formatted != licenseInput {
            licenseInput = formatted
        }
        licenseError = nil
    }

    static func fingerprint(_ code: String) -> String {
        let normalized = normalize(code)
        let digest = SHA256.hash(data: Data(normalized.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Returns the code with only its prefix and last four characters, for example
    /// LPB-••••-••••-••••-Z3DX. The full code is never stored.
    static func maskedCode(for raw: String) -> String {
        let normalized = normalize(raw)
        let prefix = String(normalized.prefix(3))
        let tail = String(normalized.suffix(4))
        return "\(prefix)-••••-••••-••••-\(tail)"
    }

    /// Masked code for activations saved by setup 1.1.0, which did not store the last four characters.
    static func maskedCodeFallback(for product: ProductID) -> String {
        return "\(product.codePrefix)-••••-••••-••••-••••"
    }

    func activate() {
        if isChecking { return }
        licenseError = nil
        if Self.normalize(licenseInput).isEmpty {
            licenseError = "Enter your license code first."
            return
        }
        isChecking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self = self else { return }
            self.isChecking = false
            guard let product = LicenseConfig.product(for: self.licenseInput) else {
                self.licenseError = "That code is not valid. Check the code and try again."
                return
            }
            let record = ActivationRecord(
                licenseFingerprint: LicenseConfig.hash(for: product),
                deviceID: self.deviceID,
                activatedAt: Date(),
                installerVersion: InstallerInfo.version,
                product: product.rawValue,
                userName: DeviceInfo.fullUserName(),
                accountName: DeviceInfo.accountName(),
                maskedCode: Self.maskedCode(for: self.licenseInput)
            )
            if ActivationStore.save(record) {
                self.licenseInput = ""
                self.selectedProduct = product
                self.licenseState = .activated(record)
                self.profileReturnStep = nil
                self.step = .profile
            } else {
                self.licenseError = "The code is valid, but the activation could not be saved on this Mac."
            }
        }
    }

    func declineLicense() {
        let alert = NSAlert()
        alert.messageText = "Are you sure you want to quit?"
        alert.informativeText = "If you quit now, PhotoForge Setup will not install anything."
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Go Back")
        if alert.runModal() == .alertFirstButtonReturn {
            NSApp.terminate(nil)
        }
    }

    // MARK: Installation

    private func shellQuote(_ value: String) -> String {
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func makeInstallScript(progressPath: String, token: Int) -> String {
        var lines: [String] = []
        lines.append("#!/bin/sh")
        lines.append("LOG=\(shellQuote(progressPath))")
        lines.append("say() { echo \"$1\" >> \"$LOG\" 2>/dev/null; echo \"$1\"; }")
        lines.append("fail() { say \"ERROR|$1\"; exit 1; }")
        lines.append("version_is_newer() {")
        lines.append("  awk -v a=\"$1\" -v b=\"$2\" 'BEGIN {")
        lines.append("    na = split(a, x, \".\"); nb = split(b, y, \".\"); n = ((na > nb) ? na : nb);")
        lines.append("    for (i = 1; i <= n; i++) { if (x[i] + 0 > y[i] + 0) exit 0; if (x[i] + 0 < y[i] + 0) exit 1; }")
        lines.append("    exit 1;")
        lines.append("  }'")
        lines.append("}")
        lines.append("install_app() {")
        lines.append("  NAME=\"$1\"; DMG=\"$2\"; MOUNT=\"$3\"")
        lines.append("  say \"BEGIN|$NAME\"")
        lines.append("  rm -rf \"$MOUNT\"")
        lines.append("  mkdir -p \"$MOUNT\" || fail \"$NAME|Could not create a temporary folder.\"")
        lines.append("  say \"MOUNT|$NAME\"")
        lines.append("  if ! hdiutil attach -nobrowse -readonly -noautoopen -mountpoint \"$MOUNT\" \"$DMG\" >/dev/null 2>&1; then")
        lines.append("    fail \"$NAME|The disk image could not be opened.\"")
        lines.append("  fi")
        lines.append("  if [ ! -d \"$MOUNT/$NAME.app\" ]; then")
        lines.append("    hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("    fail \"$NAME|The app was not found inside the disk image.\"")
        lines.append("  fi")
        lines.append("  NEWVER=$(/usr/libexec/PlistBuddy -c \"Print :CFBundleShortVersionString\" \"$MOUNT/$NAME.app/Contents/Info.plist\" 2>/dev/null)")
        lines.append("  OLDVER=$(/usr/libexec/PlistBuddy -c \"Print :CFBundleShortVersionString\" \"/Applications/$NAME.app/Contents/Info.plist\" 2>/dev/null)")
        lines.append("  if [ -n \"$NEWVER\" ] && [ -n \"$OLDVER\" ] && version_is_newer \"$OLDVER\" \"$NEWVER\"; then")
        lines.append("    hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("    rmdir \"$MOUNT\" >/dev/null 2>&1")
        lines.append("    say \"SKIP|$NAME\"")
        lines.append("    return 0")
        lines.append("  fi")
        lines.append("  say \"COPY|$NAME\"")
        lines.append("  STAGE=\"/Applications/.$NAME.app.installing\"")
        lines.append("  BACKUP=\"/Applications/.$NAME.app.backup\"")
        lines.append("  if [ ! -d \"/Applications/$NAME.app\" ] && [ -d \"$BACKUP\" ]; then")
        lines.append("    mv \"$BACKUP\" \"/Applications/$NAME.app\" >/dev/null 2>&1")
        lines.append("  fi")
        lines.append("  rm -rf \"$STAGE\" \"$BACKUP\"")
        lines.append("  if ! ditto \"$MOUNT/$NAME.app\" \"$STAGE\"; then")
        lines.append("    hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("    rm -rf \"$STAGE\"")
        lines.append("    fail \"$NAME|The app could not be copied to Applications.\"")
        lines.append("  fi")
        lines.append("  chmod -R a+rX \"$STAGE\" >/dev/null 2>&1")
        lines.append("  if [ ! -x \"$STAGE/Contents/MacOS/$NAME\" ]; then")
        lines.append("    hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("    rm -rf \"$STAGE\"")
        lines.append("    fail \"$NAME|The copied app looks incomplete.\"")
        lines.append("  fi")
        lines.append("  HAD_OLD=0")
        lines.append("  if [ -d \"/Applications/$NAME.app\" ]; then")
        lines.append("    if mv \"/Applications/$NAME.app\" \"$BACKUP\"; then")
        lines.append("      HAD_OLD=1")
        lines.append("    else")
        lines.append("      hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("      rm -rf \"$STAGE\"")
        lines.append("      fail \"$NAME|The old copy of the app could not be moved aside.\"")
        lines.append("    fi")
        lines.append("  fi")
        lines.append("  if ! mv \"$STAGE\" \"/Applications/$NAME.app\"; then")
        lines.append("    rm -rf \"$STAGE\"")
        lines.append("    if [ \"$HAD_OLD\" = \"1\" ]; then mv \"$BACKUP\" \"/Applications/$NAME.app\" >/dev/null 2>&1; fi")
        lines.append("    hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("    fail \"$NAME|The app could not be placed in Applications. The old copy was kept.\"")
        lines.append("  fi")
        lines.append("  chown -R root:wheel \"/Applications/$NAME.app\" >/dev/null 2>&1")
        lines.append("  chmod -R go-w \"/Applications/$NAME.app\" >/dev/null 2>&1")
        lines.append("  xattr -dr com.apple.quarantine \"/Applications/$NAME.app\" >/dev/null 2>&1")
        lines.append("  rm -rf \"$BACKUP\"")
        lines.append("  hdiutil detach \"$MOUNT\" -force >/dev/null 2>&1")
        lines.append("  rmdir \"$MOUNT\" >/dev/null 2>&1")
        lines.append("  say \"DONE|$NAME\"")
        lines.append("}")
        let resources = Bundle.main.resourceURL?.path ?? ""
        for (index, app) in appsForProduct.enumerated() {
            let dmgPath = resources + "/" + app.dmgFile
            let mountPath = "/tmp/pf-mount-\(token)-\(index + 1)"
            lines.append("install_app \(shellQuote(app.id)) \(shellQuote(dmgPath)) \(shellQuote(mountPath))")
        }
        lines.append("say \"ALLDONE\"")
        return lines.joined(separator: "\n") + "\n"
    }

    static func availableDiskSpace() -> Int64 {
        let url = URL(fileURLWithPath: "/Applications")
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage {
            return capacity
        }
        if let attributes = try? FileManager.default.attributesOfFileSystem(forPath: "/Applications"),
           let free = attributes[.systemFreeSize] as? Int64 {
            return free
        }
        return -1
    }

    func startInstall() {
        if case .running = installState { return }
        let available = Self.availableDiskSpace()
        if available >= 0 && available < selectedProduct.requiredInstallBytes {
            installMessage = nil
            let needed = selectedProduct == .bundle ? "about 2.5 GB" : "about 1.2 GB"
            installState = .failed("There is not enough free space on this Mac. Installation needs \(needed) in Applications. Free some space, then click Try Again.")
            return
        }
        for app in bundleApps { stage[app.id] = .waiting }
        progress = 0
        installMessage = nil
        pendingError = nil
        installState = .running

        let token = Int.random(in: 100000...999999)
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("pf-\(token)", isDirectory: true)
        let scriptURL = tmpDir.appendingPathComponent("install.sh")
        let progressURL = tmpDir.appendingPathComponent("progress.log")
        do {
            try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
            try "".write(to: progressURL, atomically: true, encoding: .utf8)
            let script = makeInstallScript(progressPath: progressURL.path, token: token)
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)
        } catch {
            installState = .failed("The setup program could not prepare the installation.")
            return
        }

        progressTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            self?.refreshProgress(from: progressURL)
        }
        RunLoop.main.add(timer, forMode: .common)
        progressTimer = timer

        let prompt = "PhotoForge Setup needs your Mac password to install \(appNamesText) in the Applications folder."
        PrivilegedRunner.runScript(at: scriptURL.path, prompt: prompt) { [weak self] result in
            DispatchQueue.main.async {
                self?.finishInstall(result: result, progressURL: progressURL, tmpDir: tmpDir)
            }
        }
    }

    private func refreshProgress(from url: URL) {
        guard let text = try? String(contentsOf: url, encoding: .utf8), !text.isEmpty else { return }
        let apps = appsForProduct
        var values: [String: Double] = [:]
        for app in apps { values[app.id] = 0 }
        var errorText: String?
        for line in text.components(separatedBy: .newlines) {
            let parts = line.components(separatedBy: "|")
            if parts.count < 2 { continue }
            let tag = parts[0]
            let id = parts[1]
            if values[id] == nil { continue }
            switch tag {
            case "BEGIN":
                if stage[id] == .waiting { stage[id] = .mounting }
                values[id] = 0.12
            case "MOUNT":
                stage[id] = .mounting
                values[id] = 0.3
            case "COPY":
                stage[id] = .copying
                values[id] = 0.6
            case "DONE":
                stage[id] = .done
                values[id] = 1.0
            case "SKIP":
                stage[id] = .kept
                values[id] = 1.0
            case "ERROR":
                stage[id] = .failed
                errorText = parts.count >= 3 ? parts[2] : "The installation failed."
            default:
                break
            }
        }
        if let errorText = errorText { pendingError = errorText }
        let total = values.values.reduce(0, +)
        progress = min(1.0, total / Double(max(1, apps.count)))
    }

    private func finishInstall(result: PrivilegedResult, progressURL: URL, tmpDir: URL) {
        progressTimer?.invalidate()
        progressTimer = nil
        refreshProgress(from: progressURL)

        if result.cancelled {
            for app in appsForProduct { stage[app.id] = .waiting }
            progress = 0
            installMessage = "The password prompt was cancelled. Click Install to try again."
            installState = .ready
            try? FileManager.default.removeItem(at: tmpDir)
            return
        }

        if result.launched {
            let text = (try? String(contentsOf: progressURL, encoding: .utf8)) ?? ""
            let lines = text.components(separatedBy: .newlines)
            let finished = lines.contains("ALLDONE")
            if finished && pendingError == nil {
                let missing = appsForProduct.filter { !FileManager.default.fileExists(atPath: $0.appPath) }
                if missing.isEmpty {
                    progress = 1.0
                    installState = .done
                    try? FileManager.default.removeItem(at: tmpDir)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                        self?.step = .finish
                    }
                    return
                }
            }
            installState = .failed(pendingError ?? "The installation did not finish. Click Try Again.")
        } else {
            installState = .failed(result.message.isEmpty ? "Administrator access was not granted." : result.message)
        }
        try? FileManager.default.removeItem(at: tmpDir)
    }

    // MARK: Finish

    func finishSetup() {
        let ids = selectedProduct.appIDs
        var failedShortcut = false
        if desktopLightCraft && ids.contains("LightCraft") && !addDesktopAlias("LightCraft") { failedShortcut = true }
        if desktopPhotoCraft && ids.contains("PhotoCraft") && !addDesktopAlias("PhotoCraft") { failedShortcut = true }
        if failedShortcut {
            let alert = NSAlert()
            alert.messageText = "A desktop shortcut could not be added"
            alert.informativeText = "The apps are still installed in Applications. To make a shortcut yourself: open Finder, go to Applications, right-click the app, choose Make Alias, and drag the alias to the Desktop."
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
        if launchLightCraft && ids.contains("LightCraft") { openInstalledApp("LightCraft") }
        if launchPhotoCraft && ids.contains("PhotoCraft") { openInstalledApp("PhotoCraft") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            NSApp.terminate(nil)
        }
    }

    /// Puts a Finder alias for an installed app on the Desktop.
    private func addDesktopAlias(_ name: String) -> Bool {
        let appURL = URL(fileURLWithPath: "/Applications/\(name).app")
        guard FileManager.default.fileExists(atPath: appURL.path),
              let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first else {
            return false
        }
        let aliasURL = desktop.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: aliasURL.path) {
            return true
        }
        do {
            let bookmark = try appURL.bookmarkData(options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
            try URL.writeBookmarkData(bookmark, to: aliasURL)
            return true
        } catch {
            do {
                try FileManager.default.createSymbolicLink(at: aliasURL, withDestinationURL: appURL)
                return true
            } catch {
                return false
            }
        }
    }

    func revealInApplications() {
        let urls = bundleApps
            .map { URL(fileURLWithPath: $0.appPath) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        if urls.isEmpty {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    private func openInstalledApp(_ name: String) {
        let url = URL(fileURLWithPath: "/Applications/\(name).app")
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: nil)
    }
}
