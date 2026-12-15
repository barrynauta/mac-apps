import AppKit
import Foundation
import Pal

/// Counts active minutes at the Mac and shows the Pal when the interval is reached.
/// Locking the screen, sleeping or being idle for two minutes starts the count again.
/// During a call (camera or microphone in use) the Pal waits until the call ends.
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var intervalMinutes: Int {
        didSet {
            UserDefaults.standard.set(intervalMinutes, forKey: "intervalMinutes")
            activeSeconds = 0
        }
    }
    /// Who steps in (menu "Character"): the bear, a sheet, or Random. Counts from the next visit.
    @Published var character: PalCharacter {
        didSet { UserDefaults.standard.set(character.setting, forKey: "character"); presenter.character = character }
    }
    /// The choices in the menu; a sheet put in the characters folder shows up within seconds.
    @Published private(set) var characters: [PalCharacter] = PalCharacter.all
    @Published private(set) var activeSeconds: TimeInterval = 0
    @Published private(set) var snoozedUntil: Date?
    @Published private(set) var waitingForCall = false

    private var screenLocked = false
    private var timer: Timer?
    private let tick: TimeInterval = 5
    private let idleReset: TimeInterval = 120
    private let presenter = PalPresenter.shared

    init() {
        let saved = UserDefaults.standard.integer(forKey: "intervalMinutes")
        intervalMinutes = saved > 0 ? saved : 20
        character = PalCharacter(setting: UserDefaults.standard.string(forKey: "character"))
        presenter.character = character
    }

    var isSnoozed: Bool {
        guard let until = snoozedUntil else { return false }
        return until > Date()
    }

    var statusLine: String {
        if let until = snoozedUntil, until > Date() {
            let sameDay = Calendar.current.isDateInToday(until)
            return "Snoozed until " + until.formatted(date: sameDay ? .omitted : .abbreviated, time: .shortened)
        }
        if waitingForCall { return "Waiting for your call to end" }
        let left = max(0, Double(intervalMinutes * 60) - activeSeconds)
        return "Next nudge in \(Int((left / 60).rounded(.up))) min"
    }

    func start() {
        Sheets.prepare()   // cut new sheets now and make their in-betweens in the background
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screenLocked = true; self?.activeSeconds = 0 }
        }
        dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.screenLocked = false }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.activeSeconds = 0 }
        }
        timer = Timer.scheduledTimer(withTimeInterval: tick, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
    }

    private func step() {
        let now = PalCharacter.all
        if now != characters { characters = now }
        if let until = snoozedUntil {
            if until > Date() { return }
            snoozedUntil = nil
            activeSeconds = 0
        }
        if screenLocked || presenter.isShowing { return }
        if Activity.idleSeconds() >= idleReset {
            activeSeconds = 0
            waitingForCall = false
            return
        }
        activeSeconds += tick
        guard activeSeconds >= Double(intervalMinutes * 60) else { return }
        if MediaUse.cameraOrMicInUse() {
            waitingForCall = true
            return
        }
        waitingForCall = false
        activeSeconds = 0
        presenter.show(line: PalModel.postureLines.randomElement()!)
    }

    func showNow() {
        activeSeconds = 0
        presenter.show(line: PalModel.postureLines.randomElement()!)
    }

    func snooze(hours: Double) {
        snoozedUntil = Date().addingTimeInterval(hours * 3600)
        waitingForCall = false
    }

    func snoozeUntilTomorrow() {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        snoozedUntil = cal.date(byAdding: .hour, value: 7, to: tomorrow)
        waitingForCall = false
    }

    func resume() {
        snoozedUntil = nil
        activeSeconds = 0
    }
}
