import Foundation

/// The user's tasks and which one is selected, persisted through a
/// `TasksStore` in the App Group so the widget can read them too.
///
/// Follows the same shape as `StudyTimer` and `AppearanceSettings`: computed
/// properties over private storage, with the `TasksStore` and the
/// `NotificationCenter` that announces changes injected for tests.
@Observable
final class TaskList {

    static let maxNameLength = 60

    private var storedTasks: [StudyTask]
    private var storedSelectionID: StudyTask.ID?

    /// The session currently collecting time, if the clock is mid-run. Not
    /// persisted: a relaunch starts a new session rather than reopening one.
    private var openSession: (taskID: StudyTask.ID, sessionID: StudySession.ID)?

    private let store: TasksStore
    private let notifications: NotificationCenter
    private let now: () -> Date

    init(
        store: TasksStore = TasksStoreDefault(),
        notifications: NotificationCenter = .default,
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.notifications = notifications
        self.now = now

        let storedTasks = store.tasks()
        // The open run isn't persisted, so a relaunch starts a new one: a
        // session still marked open was cut off by a quit or crash, and is
        // finished now.
        self.storedTasks = Self.closingSessions(in: storedTasks)
        let selectedTaskID = store.selectedTaskID()

        // A selection that no longer names a task is dropped rather than kept
        // as a dangling id.
        self.storedSelectionID = storedTasks.contains { $0.id == selectedTaskID } ? selectedTaskID : nil

        if self.storedTasks != storedTasks { persist() }
    }
}

extension TaskList {

    var tasks: [StudyTask] { storedTasks }

    /// Selecting an id that names no task clears the selection instead.
    var selectedTaskID: StudyTask.ID? {
        get { storedSelectionID }
        set {
            let id = storedTasks.contains { $0.id == newValue } ? newValue : nil
            guard id != storedSelectionID else { return }
            // Time cannot carry across tasks, so the run being recorded ends
            // with the switch.
            endSession()
            storedSelectionID = id
            store.setSelectedTaskID(id)
        }
    }

    var selectedTask: StudyTask? {
        storedTasks.first { $0.id == storedSelectionID }
    }

    /// Adds a task and selects it, so a task created mid-session starts
    /// collecting time straight away.
    ///
    /// Returns `nil` — and changes nothing — for a blank name or one that
    /// repeats an existing task.
    @discardableResult
    func add(named name: String) -> StudyTask? {
        guard let name = Self.sanitised(name), !contains(named: name) else { return nil }

        let task = StudyTask(name: name, color: TaskColor.next(after: storedTasks.map(\.color)))
        storedTasks.append(task)
        storedSelectionID = task.id
        persist()
        return task
    }

    func remove(_ id: StudyTask.ID) {
        guard let index = storedTasks.firstIndex(where: { $0.id == id }) else { return }

        storedTasks.remove(at: index)
        if openSession?.taskID == id { closeOpenSession() }
        if storedSelectionID == id { storedSelectionID = nil }
        persist()
    }

    /// Renames a task, leaving its total untouched. Returns whether it happened.
    @discardableResult
    func rename(_ id: StudyTask.ID, to name: String) -> Bool {
        guard let name = Self.sanitised(name),
              let index = storedTasks.firstIndex(where: { $0.id == id }),
              storedTasks[index].name != name,
              // A rename onto another task's name would make the two
              // indistinguishable in the picker.
              !contains(named: name, ignoring: id)
        else { return false }

        storedTasks[index].name = name
        persist()
        return true
    }

    /// Changes the icon and colour a task is drawn with.
    func restyle(_ id: StudyTask.ID, icon: TaskIcon, color: TaskColor) {
        guard let index = storedTasks.firstIndex(where: { $0.id == id }),
              storedTasks[index].icon != icon || storedTasks[index].color != color
        else { return }

        storedTasks[index].icon = icon
        storedTasks[index].color = color
        persist()
    }

    /// Credits studied time to the selected task, and to the session it is
    /// part of — opening one if the clock has just started running. Does
    /// nothing when no task is selected: the timer still runs, it just isn't
    /// counted against anything.
    func recordStudied(seconds: Int) {
        guard seconds > 0,
              let index = storedTasks.firstIndex(where: { $0.id == storedSelectionID })
        else { return }

        storedTasks[index].studiedSeconds += seconds
        record(seconds: seconds, inSessionOf: index)
        persist(notify: false)
    }

    /// Removes a recorded session, taking its time out of the task's total —
    /// the total is the sum of the runs, so the two would otherwise disagree.
    func removeSession(_ id: StudySession.ID) {
        guard let taskIndex = storedTasks.firstIndex(where: { task in
            task.sessions.contains { $0.id == id }
        }),
        let sessionIndex = storedTasks[taskIndex].sessions.firstIndex(where: { $0.id == id })
        else { return }

        let session = storedTasks[taskIndex].sessions.remove(at: sessionIndex)
        storedTasks[taskIndex].studiedSeconds = max(
            0,
            storedTasks[taskIndex].studiedSeconds - session.seconds
        )
        // Deleting the run in progress stops it collecting any more time.
        if openSession?.sessionID == id { closeOpenSession() }
        persist()
    }

    /// Moves a recorded session onto another task, taking its time with it so
    /// both totals still equal the sum of their sessions. Returns whether it
    /// happened: an unknown session or task, or the task it is already on,
    /// changes nothing.
    @discardableResult
    func moveSession(_ id: StudySession.ID, to taskID: StudyTask.ID) -> Bool {
        guard let fromIndex = storedTasks.firstIndex(where: { task in
            task.sessions.contains { $0.id == id }
        }),
        let toIndex = storedTasks.firstIndex(where: { $0.id == taskID }),
        fromIndex != toIndex,
        let sessionIndex = storedTasks[fromIndex].sessions.firstIndex(where: { $0.id == id })
        else { return false }

        let session = storedTasks[fromIndex].sessions.remove(at: sessionIndex)
        storedTasks[fromIndex].studiedSeconds = max(
            0,
            storedTasks[fromIndex].studiedSeconds - session.seconds
        )

        insert(session, into: toIndex)

        // The clock keeps counting against the selected task, so the run in
        // progress can't follow its session elsewhere: the next second starts
        // a fresh one.
        if openSession?.sessionID == id { closeOpenSession() }
        persist()
        return true
    }

    /// Records a session typed in by hand — time studied away from the
    /// timer — and adds it to the task's total. Returns the session, or `nil`
    /// — changing nothing — for an unknown task or a duration that isn't
    /// positive.
    ///
    /// The session counts every second of its span: there is no pause inside
    /// a run that was never timed.
    @discardableResult
    func addSession(to taskID: StudyTask.ID, startedAt: Date, seconds: Int) -> StudySession? {
        guard seconds > 0,
              let index = storedTasks.firstIndex(where: { $0.id == taskID })
        else { return nil }

        let session = StudySession(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(Double(seconds)),
            seconds: seconds
        )
        insert(session, into: index)
        persist()
        return session
    }

    /// Closes the run being recorded, so the next second counted starts a new
    /// session. Called when the clock is finished or reset — pausing does not
    /// end a session, it just leaves a gap inside it.
    func endSession() {
        guard openSession != nil else { return }
        closeOpenSession()
        persist()
    }

    /// The session currently collecting time, if any.
    var sessionInProgress: StudySession? {
        guard let openSession,
              let task = storedTasks.first(where: { $0.id == openSession.taskID })
        else { return nil }

        return task.sessions.first { $0.id == openSession.sessionID }
    }

    /// Every task and the selection, ready to export.
    func backup() -> StudyTimeBackup {
        StudyTimeBackup(exportedAt: now(), tasks: storedTasks, selectedTaskID: storedSelectionID)
    }

    /// Replaces every task, and its history, with the ones in a backup.
    ///
    /// Throws — and changes nothing — for a backup `validatedTasks(in:)`
    /// rejects. The run being recorded ends, since its task is being replaced.
    func restore(_ backup: StudyTimeBackup) throws {
        let tasks = try Self.validatedTasks(in: backup)

        closeOpenSession()
        // A backup exported mid-run carries that run as open, but it isn't
        // the one this clock is counting.
        storedTasks = Self.closingSessions(in: tasks)
        // Same rule as the stored selection on launch: drop one naming no task.
        storedSelectionID = tasks.contains { $0.id == backup.selectedTaskID }
            ? backup.selectedTaskID
            : nil
        persist()
    }

    /// A backup's tasks with their names tidied, or an error if they include
    /// anything the list could not have made itself: blank or repeated names,
    /// repeated ids, or negative times.
    static func validatedTasks(in backup: StudyTimeBackup) throws -> [StudyTask] {
        var taskIDs = Set<StudyTask.ID>()
        var names = Set<String>()
        var sessionIDs = Set<StudySession.ID>()

        return try backup.tasks.map { task in
            guard let name = sanitised(task.name),
                  taskIDs.insert(task.id).inserted,
                  names.insert(name.localizedLowercase).inserted,
                  task.studiedSeconds >= 0,
                  // Sessions are removed by id, so a repeat would delete the wrong one.
                  task.sessions.allSatisfy({ $0.seconds >= 0 && sessionIDs.insert($0.id).inserted })
            else { throw StudyTimeBackupError.invalidContents }

            var task = task
            task.name = name
            return task
        }
    }
}

private extension TaskList {

    /// Extends the open session, or opens one on this task.
    func record(seconds: Int, inSessionOf index: Int) {
        let end = now()
        let task = storedTasks[index]

        if openSession?.taskID == task.id,
           let sessionIndex = task.sessions.firstIndex(where: { $0.id == openSession?.sessionID }) {
            storedTasks[index].sessions[sessionIndex].endedAt = end
            storedTasks[index].sessions[sessionIndex].seconds += seconds
            return
        }

        // A run still open here belongs to another task — adding a task
        // selects it without ending the run — so it is finished now.
        closeOpenSession()

        // The seconds have already elapsed by the time they are counted, so
        // the run began that far back.
        let session = StudySession(
            startedAt: end.addingTimeInterval(-Double(seconds)),
            endedAt: end,
            seconds: seconds,
            isOpen: true
        )
        storedTasks[index].sessions.append(session)
        openSession = (taskID: task.id, sessionID: session.id)
    }

    /// Forgets the run being recorded and marks its session finished,
    /// wherever it now is — moving a session can take it to another task.
    /// Leaves persisting to the caller, which usually has more to save.
    func closeOpenSession() {
        guard let openSession else { return }
        self.openSession = nil

        for taskIndex in storedTasks.indices {
            if let sessionIndex = storedTasks[taskIndex].sessions
                .firstIndex(where: { $0.id == openSession.sessionID }) {
                storedTasks[taskIndex].sessions[sessionIndex].isOpen = false
                return
            }
        }
    }

    /// The tasks with every session marked finished.
    static func closingSessions(in tasks: [StudyTask]) -> [StudyTask] {
        tasks.map { task in
            var task = task
            for index in task.sessions.indices { task.sessions[index].isOpen = false }
            return task
        }
    }

    /// Adds a session to a task's history and total, keeping the history
    /// oldest first.
    func insert(_ session: StudySession, into index: Int) {
        let insertion = storedTasks[index].sessions
            .firstIndex { $0.startedAt > session.startedAt } ?? storedTasks[index].sessions.endIndex
        storedTasks[index].sessions.insert(session, at: insertion)
        storedTasks[index].studiedSeconds += session.seconds
    }

    func persist(notify: Bool = true) {
        store.setTasks(storedTasks)
        store.setSelectedTaskID(storedSelectionID)
        if notify {
            notifications.post(name: .tasksDidChange)
        }
    }

    func contains(named name: String, ignoring id: StudyTask.ID? = nil) -> Bool {
        storedTasks.contains {
            $0.id != id && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
        }
    }

    /// Trimmed and length-capped, or `nil` if nothing is left.
    static func sanitised(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(maxNameLength))
    }
}
