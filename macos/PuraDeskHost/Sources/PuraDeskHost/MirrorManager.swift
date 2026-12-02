import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import SwiftUI

private struct MirrorDevice: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    var allowed: Bool
    var control: Bool? = nil
}

private struct MirrorPolicy: Codable, Equatable {
    var displays: [String] = []
    var preferred: String? = nil
    var devices: [MirrorDevice] = []
    var adaptive: Bool? = nil
}

@MainActor
private final class MirrorSettings: ObservableObject {
    @Published var policy: MirrorPolicy
    @Published var displays = MirrorDisplay.available()
    @Published var profiles: Set<String> = []
    @Published var error: String?
    let directory: URL

    init(directory: URL) {
        self.directory = directory
        let file = directory.appendingPathComponent("policy.json")
        policy = (try? JSONDecoder().decode(MirrorPolicy.self, from: Data(contentsOf: file))) ?? MirrorPolicy()
        refresh()
    }

    func update(_ change: (inout MirrorPolicy) -> Void) {
        var next = policy
        change(&next)
        do {
            let data = try JSONEncoder().encode(next)
            try data.write(to: directory.appendingPathComponent("policy.json"), options: .atomic)
            policy = next
            error = nil
        } catch {
            self.error = "无法保存共享设置。"
        }
    }

    func refresh() {
        if let data = try? Data(contentsOf: directory.appendingPathComponent("policy.json")),
           let saved = try? JSONDecoder().decode(MirrorPolicy.self, from: data), saved != policy {
            policy = saved
        }
        displays = MirrorDisplay.available()
        profiles = Set(policy.devices.filter { FileManager.default.fileExists(atPath: profile($0).path) }.map(\.id))
    }

    func profile(_ device: MirrorDevice) -> URL {
        directory.appendingPathComponent(device.id).appendingPathComponent("puradesk-probe.json")
    }

    func export(_ device: MirrorDevice) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "puradesk-probe.json"
        panel.message = "此文件授权该设备访问共享屏幕，有效期最长 24 小时。请私下传输。"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(contentsOf: profile(device)).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            self.error = "无法导出配置。"
        }
    }
}

private struct MirrorSettingsView: View {
    @ObservedObject var settings: MirrorSettings
    @State private var deviceName = ""
    let endpoint: String
    let bundled: Bool
    let adaptive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("屏幕镜像").font(.largeTitle.bold())
                Text(endpoint).font(.callout.monospaced()).foregroundStyle(.secondary)
                if bundled && !CGPreflightScreenCaptureAccess() {
                    Button("授权屏幕录制") { _ = CGRequestScreenCaptureAccess() }
                }
            }
            if adaptive {
                Toggle("自适应镜像并遮黑选中的物理屏", isOn: Binding(
                    get: { settings.policy.adaptive != false },
                    set: { enabled in settings.update { $0.adaptive = enabled } }))
            }
            if !AXIsProcessTrusted() {
                Button("授权辅助功能") {
                    let key = "AXTrustedCheckOptionPrompt"
                    _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
                }
            }
            GroupBox("允许共享的屏幕") {
                VStack(alignment: .leading, spacing: 10) {
                    if settings.displays.isEmpty { Text("未发现可共享的屏幕").foregroundStyle(.secondary) }
                    ForEach(settings.displays) { display in
                        HStack {
                            Toggle(isOn: Binding(get: { settings.policy.displays.contains(display.identity) }, set: { enabled in
                                settings.update { policy in
                                    if enabled {
                                        policy.displays.append(display.identity)
                                        if policy.preferred == nil { policy.preferred = display.identity }
                                    } else {
                                        policy.displays.removeAll { $0 == display.identity }
                                        if policy.preferred == display.identity { policy.preferred = nil }
                                    }
                                }
                            })) {
                                VStack(alignment: .leading) {
                                    Text(display.name)
                                    Text("\(display.builtIn ? "内置" : "外接") · \(display.width) × \(display.height)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if settings.policy.displays.contains(display.identity) {
                                if settings.policy.preferred == display.identity {
                                    Text("默认").font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Button("设为默认") { settings.update { $0.preferred = display.identity } }
                                }
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
            }
            GroupBox("授权设备") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("设备名称", text: $deviceName)
                        Button("添加授权") {
                            let name = deviceName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !name.isEmpty else { return }
                            settings.update { $0.devices.append(MirrorDevice(id: UUID().uuidString, name: String(name.prefix(64)), allowed: true)) }
                            deviceName = ""
                        }.disabled(deviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || settings.policy.devices.count >= 12)
                    }
                    ForEach(settings.policy.devices) { device in
                        HStack {
                            Text(device.name)
                            Spacer()
                            if device.allowed {
                                Toggle("允许控制", isOn: Binding(
                                    get: { device.control == true },
                                    set: { enabled in settings.update { policy in
                                        if let index = policy.devices.firstIndex(where: { $0.id == device.id }) {
                                            policy.devices[index].control = enabled
                                        }
                                    } }))
                                if settings.profiles.contains(device.id) {
                                    Button("导出配置") { settings.export(device) }
                                } else {
                                    Text("准备配置中…").foregroundStyle(.secondary)
                                }
                                Button("撤销") { settings.update { policy in
                                    if let index = policy.devices.firstIndex(where: { $0.id == device.id }) {
                                        policy.devices[index].allowed = false
                                    }
                                } }
                            } else {
                                Text("已撤销").foregroundStyle(.secondary)
                                Button("移除记录") { settings.update { $0.devices.removeAll { $0.id == device.id } } }
                            }
                        }
                    }
                }.padding(6)
            }
            if let error = settings.error { Text(error).foregroundStyle(.red) }
            Spacer(minLength: 0)
        }.padding(22).frame(minWidth: 470, minHeight: 360)
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in settings.refresh() }
    }
}

@MainActor
final class MirrorManager: NSObject, NSApplicationDelegate {
    private let directory: URL
    private let endpoint: String
    private var window: NSWindow?
    private let server: Process?
    private let adaptive: Bool

    init(directory: URL, endpoint: String, server: Process?, adaptive: Bool) {
        self.directory = directory
        self.endpoint = endpoint
        self.server = server
        self.adaptive = adaptive
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let content = MirrorSettingsView(settings: MirrorSettings(directory: directory), endpoint: endpoint, bundled: server != nil, adaptive: adaptive)
        let window = NSWindow(contentViewController: NSHostingController(rootView: ScrollView { content }))
        window.title = "PuraDesk"
        window.setContentSize(NSSize(width: 540, height: 480))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = window
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        if let server, server.isRunning { server.terminate() }
    }

    static func launchApp(address: String?) {
        let address = address ?? Host.current().addresses.first { value in
            let octets = value.split(separator: ".").compactMap { UInt8($0) }
            guard octets.count == 4 else { return false }
            return octets[0] == 10 || (octets[0] == 192 && octets[1] == 168) ||
                (octets[0] == 172 && (16...31).contains(octets[1]))
        }
        guard let address, let resources = Bundle.main.resourceURL, let executable = Bundle.main.executablePath else {
            startupError("请先让 Mac 连接局域网。")
            return
        }
        let directory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PuraDesk/Mirror Session", isDirectory: true)
        let process = Process()
        process.executableURL = resources.appendingPathComponent("node")
        process.arguments = [resources.appendingPathComponent("lan-probe.mjs").path, address, "7445", "--managed", "--headless",
                             "--workspace=" + directory.path, "--capture-executable=" + executable]
        let provider = try? String(contentsOf: resources.appendingPathComponent("display-provider.txt"), encoding: .utf8)
        let adaptive = provider.map { $0.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: $0) } ?? false
        if adaptive, let provider { process.arguments?.append("--adaptive-provider=" + provider) }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            try process.run()
            run(directory: directory, endpoint: address + ":7445", server: process, adaptive: adaptive)
        } catch {
            startupError("无法启动共享服务。")
        }
    }

    private static func startupError(_ message: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

    static func run(directory: URL, endpoint: String, server: Process? = nil, adaptive: Bool = false) {
        let app = NSApplication.shared
        let delegate = MirrorManager(directory: directory, endpoint: endpoint, server: server, adaptive: adaptive)
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        let menu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出 PuraDesk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        app.mainMenu = menu
        withExtendedLifetime(delegate) { app.run() }
    }
}
