import AppKit

/// Đồng hồ nhắc: cứ vài giây xét một lần xem có nên hiện thẻ không (theo ReminderPolicy).
@MainActor
final class ReminderCenter {
    private let state: AppState
    private let cards: CardController
    private var timer: Timer?
    private var activeSince = Date()
    private var screenLocked = false
    private var observers: [NSObjectProtocol] = []

    init(state: AppState, cards: CardController) {
        self.state = state
        self.cards = cards
    }

    private static let inputEventTypes: [CGEventType] = [
        .keyDown, .flagsChanged, .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .scrollWheel,
    ]

    /// Số giây kể từ lần cuối có thao tác bàn phím hoặc chuột.
    static func idleSeconds() -> TimeInterval {
        inputEventTypes.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
    }

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        let dn = DistributedNotificationCenter.default()
        func lock(_ locked: Bool) -> (Notification) -> Void {
            return { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.screenLocked = locked
                    if !locked { self?.activeSince = Date() }
                }
            }
        }
        observers.append(ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main, using: lock(true)))
        observers.append(ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main, using: lock(false)))
        observers.append(ws.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main, using: lock(true)))
        observers.append(ws.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main, using: lock(false)))
        observers.append(dn.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: lock(true)))
        observers.append(dn.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main, using: lock(false)))

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        // Chạy một lần ngay để soạn thẻ AI cho cụm đang có.
        state.housekeeping()
        state.reloadErrorLog(force: true)
        state.enrichPending()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        for o in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(o)
            DistributedNotificationCenter.default().removeObserver(o)
        }
        observers.removeAll()
    }

    /// Thử nhắc ngay (dùng khi kiểm tra): bỏ qua khoảng cách và giờ yên tĩnh nhưng vẫn cần có thẻ.
    func remindNow() {
        guard let item = state.nextCandidate(includeNotDue: true, ignoreNewCap: true) else { return }
        state.recordPrompt(item, reminder: true)
        cards.showReminder(itemID: item.id)
    }

    func tick() {
        let now = Date()
        let s = state.settings
        state.housekeeping(now: now)
        state.reloadErrorLog(now: now)
        state.enrichPending()

        let idle = Self.idleSeconds()
        if idle > Double(s.reminders.maxIdleMinutes) * 60 { activeSince = now }

        let pinned = state.pinnedDue(now: now)
        let candidate = pinned ?? state.nextCandidate()
        let ctx = ReminderContext(
            now: now,
            lastPromptAt: state.data.runtime.lastPromptAt,
            promptsToday: state.promptsToday,
            pausedUntil: state.data.runtime.pausedUntil,
            idleSeconds: idle,
            activeForSeconds: now.timeIntervalSince(activeSince),
            screenLocked: screenLocked,
            cardVisible: cards.isVisible,
            hasCandidate: candidate != nil,
            pinnedDue: pinned != nil)
        let decision = ReminderPolicy.decide(ctx, s.reminders, calendar: s.calendar)
        if state.reminderDecision != decision { state.reminderDecision = decision }
        guard case .show = decision, let item = candidate else { return }
        state.recordPrompt(item, reminder: true)
        cards.showReminder(itemID: item.id, pinned: pinned != nil)
    }
}
