import AppKit
import ServiceManagement
import SwiftUI

@main
struct PosturePalApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent().environmentObject(state)
        } label: {
            Image(nsImage: MenuIcon.make(snoozed: state.isSnoozed))
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            MainActor.assumeIsolated { Snapshot.render(to: args[i + 1]) }
            exit(0)
        }
        if let i = args.firstIndex(of: "--icon"), i + 1 < args.count {
            MainActor.assumeIsolated { IconExport.render(to: args[i + 1]) }
            exit(0)
        }
        NSApp.setActivationPolicy(.accessory)
        if args.contains("--show") {
            // one visit, then quit: for checking the animation (see README)
            MainActor.assumeIsolated { PalPresenter.once() }
            return
        }
        MainActor.assumeIsolated { AppState.shared.start() }
    }
}

struct MenuContent: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Text(state.statusLine)
        Divider()
        Button("Show Pal now") { state.showNow() }
        Divider()
        if state.isSnoozed {
            Button("Resume") { state.resume() }
        } else {
            Button("Snooze 1 hour") { state.snooze(hours: 1) }
            Button("Snooze until tomorrow") { state.snoozeUntilTomorrow() }
        }
        Picker("Remind every", selection: $state.intervalMinutes) {
            ForEach([10, 15, 20, 30, 45, 60], id: \.self) { Text("\($0) minutes").tag($0) }
        }
        Toggle("Open at login", isOn: Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { on in
                if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
                state.objectWillChange.send()
            }
        ))
        Divider()
        Button("Quit Posture Pal") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
