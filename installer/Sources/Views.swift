import SwiftUI
import AppKit

enum Brand {
    static let accent = Color(red: 0.36, green: 0.30, blue: 0.86)
    static let warm = Color(red: 0.97, green: 0.55, blue: 0.22)
}

extension BundleApp {
    var icon: NSImage {
        NSImage(named: iconName) ?? NSImage()
    }
}

enum TermsText {
    static let body: String = {
        if let url = Bundle.main.url(forResource: "Terms", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return text
        }
        return "The license agreement text could not be loaded."
    }()
}

// MARK: - Selectable terms
// SwiftUI's .textSelection needs macOS 12; this works on macOS 11.

struct SelectableTermsView: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = NSColor.textBackgroundColor
        guard let textView = scroll.documentView as? NSTextView else { return scroll }

        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = true
        textView.backgroundColor = NSColor.textBackgroundColor
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 3
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: para
        ]
        textView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attributes))
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {}
}

// MARK: - Root

struct RootView: View {
    @EnvironmentObject var model: InstallerModel

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()
                .frame(width: 212)
            ZStack {
                Color(NSColor.windowBackgroundColor)
                switch model.step {
                case .welcome: WelcomeView()
                case .license: TermsView()
                case .key: KeyView()
                case .install: InstallView()
                case .finish: FinishView()
                case .profile: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 760, idealWidth: 820, maxWidth: .infinity, minHeight: 520, idealHeight: 560, maxHeight: .infinity)
        .accentColor(Brand.accent)
    }
}

extension View {
    /// Caps the width of page content on wide windows and keeps it centered.
    func pageFrame(maxWidth: CGFloat = 780) -> some View {
        self.frame(maxWidth: maxWidth, maxHeight: .infinity, alignment: .topLeading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @EnvironmentObject var model: InstallerModel

    private var steps: [SetupStep] { model.visibleSteps }
    private var currentIndex: Int { steps.firstIndex(of: model.step) ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSImage(named: "AppIcon") ?? NSImage())
                    .resizable()
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PhotoForge").font(.system(size: 13, weight: .bold))
                    Text("Setup").font(.system(size: 13, weight: .bold))
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 20)
            .padding(.bottom, 18)

            Divider().opacity(0.6)

            VStack(alignment: .leading, spacing: 15) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    StepRow(step: step, isPast: index < currentIndex, isCurrent: index == currentIndex)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 22)

            Spacer()

            Text("Version \(InstallerInfo.version)")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(NSColor.underPageBackgroundColor))
    }
}

struct StepRow: View {
    let step: SetupStep
    let isPast: Bool
    let isCurrent: Bool

    private var labelColor: Color {
        if isCurrent { return .primary }
        if isPast { return Color.primary.opacity(0.7) }
        return .secondary
    }

    var body: some View {
        HStack(spacing: 9) {
            icon
            Text(step.title)
                .font(.system(size: 13, weight: isCurrent ? .semibold : .regular))
                .foregroundColor(labelColor)
        }
    }

    @ViewBuilder private var icon: some View {
        if isPast {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13))
                .foregroundColor(Brand.accent)
        } else if isCurrent {
            Image(systemName: "circle.inset.filled")
                .font(.system(size: 13))
                .foregroundColor(Brand.accent)
        } else {
            Image(systemName: "circle")
                .font(.system(size: 13))
                .foregroundColor(Color.gray.opacity(0.5))
        }
    }
}

// MARK: - Shared pieces

struct BottomButtons<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                content
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
    }
}

struct NoticeBox: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(color)
            Text(text)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.35), lineWidth: 1))
    }
}

struct AppCard: View {
    let app: BundleApp

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 14, weight: .semibold))
                Text("Version \(app.version)")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Text(app.sizeText)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.25), lineWidth: 1))
    }
}

// MARK: - Welcome

struct WelcomeView: View {
    @EnvironmentObject var model: InstallerModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Welcome to PhotoForge Setup")
                    .font(.system(size: 24, weight: .bold))
                Text("This setup installs LightCraft, PhotoCraft, or both on your Mac. Paste your license code and setup installs what it unlocks. Click Continue to begin.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    ForEach(bundleApps) { app in
                        AppCard(app: app)
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Brand.accent)
                    Text("Have your license code ready. You will enter it after the license agreement.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .pageFrame()

            BottomButtons {
                Spacer()
                Button("Continue") { model.step = .license }
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

// MARK: - License agreement

struct TermsView: View {
    @EnvironmentObject var model: InstallerModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text("License Agreement")
                    .font(.system(size: 24, weight: .bold))
                Text("Please read the terms below before you install LightCraft or PhotoCraft.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                SelectableTermsView(text: TermsText.body)
                .background(Color(NSColor.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.3), lineWidth: 1))
                .frame(maxHeight: .infinity)
                Toggle("I have read and agree to the License Agreement", isOn: $model.agreed)
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .pageFrame()

            BottomButtons {
                Button("Decline") { model.declineLicense() }
                    .controlSize(.large)
                Spacer()
                Button("Continue") { model.step = .key }
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.agreed)
            }
        }
    }
}

// MARK: - License key

struct KeyView: View {
    @EnvironmentObject var model: InstallerModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                Text("License Key")
                    .font(.system(size: 24, weight: .bold))
                Text("Paste the code you received. PhotoForge Setup finds what you bought — LightCraft, PhotoCraft, or the PhotoForge Bundle — and activates this Mac.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 470, alignment: .leading)

                VStack(alignment: .leading, spacing: 10) {
                    Text("License code")
                        .font(.system(size: 12, weight: .semibold))
                    HStack(spacing: 10) {
                        TextField("XXXX-XXXX-XXXX-XXXX", text: Binding(
                            get: { model.licenseInput },
                            set: { model.setLicenseInput($0) }
                        ))
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .font(.system(size: 17, weight: .medium, design: .monospaced))
                            .frame(minWidth: 220, idealWidth: 300, maxWidth: 360)
                            .disabled(model.isChecking)
                        Button(model.isChecking ? "Checking…" : "Activate") { model.activate() }
                            .controlSize(.large)
                            .keyboardShortcut(.defaultAction)
                            .disabled(model.isChecking || InstallerModel.normalize(model.licenseInput).isEmpty)
                    }
                    if let error = model.licenseError {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.red)
                            Text(error)
                                .font(.system(size: 12))
                                .foregroundColor(.red)
                        }
                    }
                    Text("Setup saves only a fingerprint and a masked code on this Mac.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(NSColor.controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.25), lineWidth: 1))

                HStack(spacing: 8) {
                    Text("Works with")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    KeyChip(icons: ["LightCraft"], text: "LightCraft")
                    KeyChip(icons: ["PhotoCraft"], text: "PhotoCraft")
                    KeyChip(icons: ["LightCraft", "PhotoCraft"], text: "PhotoForge Bundle")
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Text("This Mac: \(DeviceInfo.machineName())  ·  Device ID \(model.deviceID)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .pageFrame()

            BottomButtons {
                Button("Back") { model.step = .license }
                    .controlSize(.large)
                Spacer()
            }
        }
    }
}

struct KeyChip: View {
    let icons: [String]
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            HStack(spacing: 2) {
                ForEach(icons, id: \.self) { name in
                    Image(nsImage: NSImage(named: name) ?? NSImage())
                        .resizable()
                        .frame(width: 16, height: 16)
                }
            }
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color(NSColor.controlBackgroundColor)))
        .overlay(Capsule().stroke(Color.gray.opacity(0.22), lineWidth: 1))
    }
}

// MARK: - License profile

struct ProfileView: View {
    @EnvironmentObject var model: InstallerModel

    private var record: ActivationRecord? {
        switch model.licenseState {
        case .previouslyActivated(let record), .activated(let record): return record
        case .idle: return nil
        }
    }

    private var product: ProductID {
        if let record = record, let stored = ProductID(rawValue: record.product) { return stored }
        return model.selectedProduct
    }

    private var productApps: [BundleApp] {
        bundleApps.filter { product.appIDs.contains($0.id) }
    }

    private var fullName: String {
        let saved = record?.userName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return saved.isEmpty ? DeviceInfo.fullUserName() : saved
    }

    private var accountName: String {
        let saved = record?.accountName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return saved.isEmpty ? DeviceInfo.accountName() : saved
    }

    private var maskedCode: String {
        if let code = record?.maskedCode, !code.isEmpty { return code }
        return InstallerModel.maskedCodeFallback(for: product)
    }

    private var initials: String {
        let parts = fullName.split(separator: " ").map(String.init)
        if parts.count >= 2, let first = parts.first?.first, let last = parts.last?.first {
            return String([first, last]).uppercased()
        }
        let short = fullName.prefix(2)
        return short.isEmpty ? "PF" : String(short).uppercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("My License")
                            .font(.system(size: 24, weight: .bold))
                        Spacer()
                        Text("Saved on this Mac · works offline")
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                    }
                    hero
                    HStack(alignment: .top, spacing: 12) {
                        licenseCard
                        machineCard
                    }
                    appsCard
                }
                .padding(.horizontal, 26)
                .padding(.top, 20)
                .padding(.bottom, 12)
                .frame(maxWidth: 800, alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            BottomButtons {
                if model.profileReturnStep == .finish {
                    Button("Back to Finish") { model.step = .finish }
                        .controlSize(.large)
                } else {
                    Button("Quit") { NSApp.terminate(nil) }
                        .controlSize(.large)
                }
                Spacer()
                Button(model.allPurchasedAppsInstalled ? "Reinstall Apps" : "Install \(model.appNamesText)") {
                    model.profileReturnStep = nil
                    model.step = .install
                }
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var hero: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(
                    colors: [
                        Color(red: 0.27, green: 0.22, blue: 0.78),
                        Color(red: 0.48, green: 0.31, blue: 0.86),
                        Color(red: 0.95, green: 0.55, blue: 0.24)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 170, height: 170)
                .offset(x: 40, y: -78)
            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 120, height: 120)
                .offset(x: -46, y: 86)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text(initials)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 50, height: 50)
                        .background(Circle().fill(Color.white.opacity(0.22)))
                        .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fullName)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("@\(accountName)")
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(red: 0.36, green: 0.95, blue: 0.58))
                            .frame(width: 7, height: 7)
                        Text("Active")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.2)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 1))
                }
                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        ForEach(productApps) { app in
                            Image(nsImage: app.icon)
                                .resizable()
                                .frame(width: 32, height: 32)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(product.title)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Single-Mac license")
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var licenseCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            cardHeader(icon: "key.fill", tint: Brand.accent, title: "License")
            HStack(alignment: .top, spacing: 10) {
                field("Plan", product.title)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Status")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(red: 0.16, green: 0.66, blue: 0.34))
                            .frame(width: 6, height: 6)
                        Text("Active")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(Color(red: 0.10, green: 0.50, blue: 0.25))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            field("License code", maskedCode, mono: true)
            Text("Only the last four characters are saved on this Mac.")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.gray.opacity(0.22), lineWidth: 1))
    }

    private var machineCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            cardHeader(icon: "desktopcomputer", tint: Brand.warm, title: "This Mac")
            field("Computer", DeviceInfo.machineName())
            field("Device ID", record?.deviceID ?? model.deviceID, mono: true)
            field("Activated", record.map { DeviceInfo.dateText($0.activatedAt) } ?? "—")
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.gray.opacity(0.22), lineWidth: 1))
    }

    private var appsCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            cardHeader(icon: "square.stack.3d.up.fill", tint: Brand.accent, title: "Your apps")
            HStack(spacing: 10) {
                ForEach(productApps) { app in
                    appTile(app)
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.gray.opacity(0.22), lineWidth: 1))
    }

    private func cardHeader(icon: String, tint: Color, title: String) -> some View {
        HStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 22, height: 22)
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(tint)
            }
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
        }
    }

    private func field(_ label: String, _ value: String, mono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: mono ? 11.5 : 12.5, weight: .semibold, design: mono ? .monospaced : .default))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func appTile(_ app: BundleApp) -> some View {
        let installed = FileManager.default.fileExists(atPath: app.appPath)
        return HStack(spacing: 9) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Text("Version \(app.version)")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Image(systemName: installed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 12))
                    .foregroundColor(installed ? Color(red: 0.16, green: 0.66, blue: 0.34) : Color.secondary)
                Text(installed ? "Installed" : "Not installed")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(installed ? Color(red: 0.10, green: 0.50, blue: 0.25) : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(NSColor.windowBackgroundColor).opacity(0.7)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.gray.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - Install

struct InstallView: View {
    @EnvironmentObject var model: InstallerModel

    private var isBusy: Bool {
        switch model.installState {
        case .running, .done: return true
        case .ready, .failed: return false
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Installing")
                    .font(.system(size: 24, weight: .bold))
                switch model.installState {
                case .ready:
                    Text("Click Install to place \(model.appNamesText) in your Applications folder. macOS will ask for your password once.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let message = model.installMessage {
                        NoticeBox(text: message, color: Brand.warm)
                    }
                    appList
                case .running:
                    Text("Please wait while PhotoForge Setup installs your apps.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    appList
                    ProgressView(value: min(max(model.progress, 0.02), 1.0))
                        .progressViewStyle(LinearProgressViewStyle())
                        .accentColor(Brand.accent)
                case .done:
                    Text("Finishing up…")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    appList
                    ProgressView(value: 1.0)
                        .progressViewStyle(LinearProgressViewStyle())
                        .accentColor(Brand.accent)
                case .failed(let message):
                    NoticeBox(text: message, color: .red)
                    appList
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .pageFrame()

            BottomButtons {
                Button("Back") { model.step = model.isActivated ? .profile : .key }
                    .controlSize(.large)
                    .disabled(isBusy)
                Spacer()
                if case .failed = model.installState {
                    Button("Try Again") { model.startInstall() }
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Install") { model.startInstall() }
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                        .disabled(isBusy)
                }
            }
        }
    }

    private var appList: some View {
        VStack(spacing: 10) {
            ForEach(model.appsForProduct) { app in
                InstallRow(app: app, stage: model.stage[app.id] ?? .waiting)
            }
        }
    }
}

struct InstallRow: View {
    let app: BundleApp
    let stage: AppStage

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 14, weight: .semibold))
                Text(stage.label)
                    .font(.system(size: 12))
                    .foregroundColor(stage == .failed ? Color.red : Color.secondary)
            }
            Spacer()
            statusIcon
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(NSColor.controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.25), lineWidth: 1))
    }

    @ViewBuilder private var statusIcon: some View {
        switch stage {
        case .waiting:
            Image(systemName: "circle")
                .foregroundColor(Color.gray.opacity(0.45))
        case .mounting, .copying:
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle())
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(.green)
        case .kept:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(Brand.accent)
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(.red)
        }
    }
}

// MARK: - Finish

struct FinishView: View {
    @EnvironmentObject var model: InstallerModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Setup Complete")
                    .font(.system(size: 24, weight: .bold))
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.green)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PhotoForge Setup is done. \(model.appNamesText) \(model.appsForProduct.count > 1 ? "are" : "is") installed and this Mac is activated.")
                            .font(.system(size: 14, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(model.versionListText) \(model.appsForProduct.count > 1 ? "are" : "is") now in your Applications folder. Your license is saved on this Mac.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(NSColor.controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.3), lineWidth: 1))

                NoticeBox(
                    text: "Keep the apps as installed. Do not update, replace, or reinstall them. An update can stop this setup and your license from working.",
                    color: Brand.warm
                )

                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Open after setup")
                            .font(.system(size: 12, weight: .semibold))
                        if model.appsForProduct.contains(where: { $0.id == "LightCraft" }) {
                            Toggle("LightCraft", isOn: $model.launchLightCraft)
                                .font(.system(size: 13))
                        }
                        if model.appsForProduct.contains(where: { $0.id == "PhotoCraft" }) {
                            Toggle("PhotoCraft", isOn: $model.launchPhotoCraft)
                                .font(.system(size: 13))
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Add to Desktop")
                            .font(.system(size: 12, weight: .semibold))
                        if model.appsForProduct.contains(where: { $0.id == "LightCraft" }) {
                            Toggle("LightCraft", isOn: $model.desktopLightCraft)
                                .font(.system(size: 13))
                        }
                        if model.appsForProduct.contains(where: { $0.id == "PhotoCraft" }) {
                            Toggle("PhotoCraft", isOn: $model.desktopPhotoCraft)
                                .font(.system(size: 13))
                        }
                    }
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .pageFrame()

            BottomButtons {
                Button("Show in Applications") { model.revealInApplications() }
                    .controlSize(.large)
                Button("View License") { model.openProfile(from: .finish) }
                    .controlSize(.large)
                Spacer()
                Button("Finish") { model.finishSetup() }
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
