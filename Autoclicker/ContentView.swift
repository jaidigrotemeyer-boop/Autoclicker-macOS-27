import SwiftUI
import Carbon.HIToolbox
import ApplicationServices
import AppKit

/// Kürzel für die globale Stopp-Tastenkombination: ⌃⌥⌘S
let stopShortcutDescription = "⌃⌥⌘S"

/// C-Callback des Carbon-Hotkeys (läuft auf dem Main-Thread). Stoppt sofort und synchron.
private func hotKeyHandler(_: EventHandlerCallRef?, _: EventRef?, _: UnsafeMutableRawPointer?) -> OSStatus {
    MainActor.assumeIsolated {
        Clicker.shared.stop(reason: "Gestoppt per \(stopShortcutDescription).")
    }
    return noErr
}

/// Führt wiederholte Linksklicks an der aktuellen Mausposition aus.
@Observable
final class Clicker {
    static let shared = Clicker()

    /// Wartezeit vor dem ersten Klick, damit man die Maus positionieren kann.
    static let countdownSeconds = 3
    /// Untergrenze, damit sich das System nicht überlastet und Stoppen immer möglich bleibt.
    static let minimumInterval = 0.05

    var interval = 1.0
    private(set) var isRunning = false
    private(set) var countdown: Int?
    private(set) var clickCount = 0
    private(set) var status = "Bereit."
    private(set) var isTrusted = AXIsProcessTrusted()

    private var task: Task<Void, Never>?
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    private init() {}

    // MARK: Hotkey

    /// Registriert ⌃⌥⌘S systemweit. Funktioniert ohne Bedienungshilfen-Berechtigung.
    @discardableResult
    func registerStopHotKey() -> Bool {
        if hotKeyRef != nil { return true }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        guard InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &spec, nil, &handlerRef) == noErr else {
            return false
        }
        let id = EventHotKeyID(signature: OSType(0x4143_4B52), id: 1)
        let modifiers = UInt32(controlKey | optionKey | cmdKey)
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_S), modifiers, id,
                                         GetApplicationEventTarget(), 0, &hotKeyRef)
        if result != noErr {
            if let handlerRef { RemoveEventHandler(handlerRef) }
            handlerRef = nil
            return false
        }
        return true
    }

    func unregisterStopHotKey() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }

    // MARK: Berechtigung

    func refreshTrust() {
        isTrusted = AXIsProcessTrusted()
    }

    /// Löst den System-Dialog aus; die Berechtigung selbst erteilt nur der Nutzer.
    func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        isTrusted = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// Öffnet nur das Einstellungsfenster, ändert aber nichts.
    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Start / Stopp

    func start() {
        guard !isRunning else { return }
        refreshTrust()
        guard isTrusted else {
            status = "Bedienungshilfen-Berechtigung fehlt."
            return
        }
        // Ohne funktionierende Stopp-Tastenkombination wird nicht gestartet.
        guard registerStopHotKey() else {
            status = "Stopp-Tastenkombination \(stopShortcutDescription) konnte nicht registriert werden."
            return
        }
        interval = max(interval, Self.minimumInterval)
        clickCount = 0
        isRunning = true
        task = Task { await run() }
    }

    func stop(reason: String = "Gestoppt.") {
        task?.cancel()
        task = nil
        guard isRunning else { return }
        isRunning = false
        countdown = nil
        status = reason
    }

    private func run() async {
        for remaining in stride(from: Self.countdownSeconds, through: 1, by: -1) {
            countdown = remaining
            status = "Start in \(remaining) s – Maus positionieren."
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
        }
        countdown = nil
        status = "Läuft – Stopp mit \(stopShortcutDescription)."

        while !Task.isCancelled {
            guard AXIsProcessTrusted() else {
                isTrusted = false
                stop(reason: "Berechtigung entzogen – gestoppt.")
                return
            }
            clickAtCurrentPosition()
            clickCount += 1
            try? await Task.sleep(for: .seconds(interval))
        }
    }

    private func clickAtCurrentPosition() {
        // Aktuelle Mausposition in globalen Quartz-Koordinaten.
        let position = CGEvent(source: nil)?.location ?? .zero
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: nil, mouseType: type,
                    mouseCursorPosition: position, mouseButton: .left)?
                .post(tap: .cghidEventTap)
        }
    }
}

struct ContentView: View {
    @State private var clicker = Clicker.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !clicker.isTrusted {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Bedienungshilfen-Berechtigung nötig")
                        .font(.headline)
                    Text("macOS erlaubt das Senden von Klicks nur Apps, die unter Systemeinstellungen › Datenschutz & Sicherheit › Bedienungshilfen aktiviert wurden. Aktiviere dort „Autoclicker“ selbst; die App ändert nichts automatisch.")
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Berechtigung anfragen") { clicker.requestTrust() }
                        Button("Einstellungen öffnen") { clicker.openAccessibilitySettings() }
                    }
                }
                .padding(10)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Text("Intervall:")
                TextField("Sekunden", value: $clicker.interval,
                          format: .number.precision(.fractionLength(0...2)))
                    .frame(width: 70)
                    .multilineTextAlignment(.trailing)
                    .disabled(clicker.isRunning)
                Text("s")
            }

            HStack {
                Button("Start") { clicker.start() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(clicker.isRunning)
                Button("Stopp") { clicker.stop() }
                    .disabled(!clicker.isRunning)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(clicker.status)
                Text("Klicks: \(clicker.clickCount)")
                    .foregroundStyle(.secondary)
                Text("Globales Stoppen: \(stopShortcutDescription) · Wartezeit vor dem ersten Klick: \(Clicker.countdownSeconds) s")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 420)
        .onAppear {
            clicker.registerStopHotKey()
            clicker.refreshTrust()
        }
        // Berechtigung neu prüfen, sobald man aus den Systemeinstellungen zurückkehrt.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            clicker.refreshTrust()
        }
    }
}

#Preview {
    ContentView()
}
