import Foundation
import Testing
@testable import studytime

struct StudyTimeBackupTests {

    let store = InMemoryKeyValueStore()
    /// Has a fractional part, so a round trip that dropped it would show.
    let date = Date(timeIntervalSinceReferenceDate: 800_000_000.25)

    /// Two tasks, the first with a finished session and the second selected.
    func populatedList() -> TaskList {
        let tasks = TaskList(store: InMemoryKeyValueStore(), now: { [date] in date })
        tasks.add(named: "Maths")
        tasks.recordStudied(seconds: 90)
        tasks.endSession()
        tasks.add(named: "Reading")
        return tasks
    }

    @Test func aBackupSurvivesTheRoundTripThroughAFile() throws {
        let backup = populatedList().backup()

        let decoded = try StudyTimeBackup.decoded(from: backup.encoded())

        #expect(decoded == backup)
        #expect(decoded.version == StudyTimeBackup.currentVersion)
    }

    @Test func restoringReplacesEveryTaskAndTheSelection() throws {
        let source = populatedList()
        let target = TaskList(store: store)
        target.add(named: "Old")

        try target.restore(source.backup())

        #expect(target.tasks == source.tasks)
        #expect(target.selectedTaskID == source.selectedTaskID)
    }

    @Test func aRestoreSurvivesRelaunch() throws {
        let source = populatedList()
        try TaskList(store: store).restore(source.backup())

        // A second list over the same store stands in for a relaunch.
        let relaunched = TaskList(store: store)
        #expect(relaunched.tasks == source.tasks)
        #expect(relaunched.selectedTaskID == source.selectedTaskID)
    }

    @Test func restoringEndsTheSessionInProgress() throws {
        let target = TaskList(store: store)
        target.add(named: "Maths")
        target.recordStudied(seconds: 5)
        #expect(target.sessionInProgress != nil)

        try target.restore(populatedList().backup())

        #expect(target.sessionInProgress == nil)
    }

    /// A backup exported mid-run carries that run as open; this clock isn't
    /// counting it, so it comes back finished.
    @Test func restoringABackupTakenMidRunClosesItsOpenSession() throws {
        let source = TaskList(store: InMemoryKeyValueStore(), now: { [date] in date })
        source.add(named: "Maths")
        source.recordStudied(seconds: 30)
        #expect(source.tasks.first?.sessions.first?.isOpen == true)

        let target = TaskList(store: store)
        try target.restore(source.backup())

        #expect(target.tasks.first?.sessions.map(\.seconds) == [30])
        #expect(target.tasks.first?.sessions.first?.isOpen == false)
        #expect(target.sessionInProgress == nil)
    }

    @Test func aSelectionNamingNoTaskIsDropped() throws {
        var backup = populatedList().backup()
        backup.selectedTaskID = UUID()
        let target = TaskList(store: store)

        try target.restore(backup)

        #expect(target.selectedTaskID == nil)
    }

    @Test func namesAreTidiedOnRestore() throws {
        var backup = populatedList().backup()
        backup.tasks[0].name = "  Maths  "
        let target = TaskList(store: store)

        try target.restore(backup)

        #expect(target.tasks[0].name == "Maths")
    }

    @Test func aBackupWithRepeatedNamesIsRejectedAndChangesNothing() {
        var backup = populatedList().backup()
        backup.tasks[1].name = " maths "
        let target = TaskList(store: store)
        target.add(named: "Old")

        #expect(throws: StudyTimeBackupError.invalidContents) {
            try target.restore(backup)
        }
        #expect(target.tasks.map(\.name) == ["Old"])
    }

    @Test func aBackupWithABlankNameIsRejected() {
        var backup = populatedList().backup()
        backup.tasks[0].name = "   "

        #expect(throws: StudyTimeBackupError.invalidContents) {
            try TaskList(store: store).restore(backup)
        }
    }

    @Test func aBackupWithRepeatedSessionsIsRejected() {
        var backup = populatedList().backup()
        backup.tasks[1].sessions = backup.tasks[0].sessions

        #expect(throws: StudyTimeBackupError.invalidContents) {
            try TaskList(store: store).restore(backup)
        }
    }

    @Test func aFileFromANewerVersionIsRefused() {
        let data = Data(#"{"version": 99, "somethingNew": true}"#.utf8)

        #expect(throws: StudyTimeBackupError.newerVersion(99)) {
            try StudyTimeBackup.decoded(from: data)
        }
    }

    @Test func somethingThatIsNotABackupIsUnreadable() {
        #expect(throws: StudyTimeBackupError.unreadable) {
            try StudyTimeBackup.decoded(from: Data("not json".utf8))
        }
        #expect(throws: StudyTimeBackupError.unreadable) {
            try StudyTimeBackup.decoded(from: Data(#"{"version": 1}"#.utf8))
        }
    }

    // MARK: - Open sessions in a file

    /// A list with a finished session and the run still being counted.
    private func listMidRun() -> TaskList {
        let tasks = TaskList(store: InMemoryKeyValueStore(), now: { [date] in date })
        tasks.add(named: "Maths")
        tasks.recordStudied(seconds: 90)
        tasks.endSession()
        tasks.recordStudied(seconds: 30)
        return tasks
    }

    /// The `isOpen` value of each session in an encoded file, read as plain
    /// JSON so the test sees what is actually written.
    private func openFlags(in data: Data) throws -> [Bool?] {
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let tasks = try #require(root["tasks"] as? [[String: Any]])
        return tasks.flatMap { task in
            (task["sessions"] as? [[String: Any]] ?? []).map { $0["isOpen"] as? Bool }
        }
    }

    @Test func aFileExportedMidRunMarksOnlyTheRunOpen() throws {
        let data = try listMidRun().backup().encoded()

        #expect(try openFlags(in: data) == [false, true])
    }

    /// Before restoring, a file round-trips exactly — the flag included.
    @Test func aFileRoundTripKeepsTheOpenFlag() throws {
        let backup = listMidRun().backup()

        let decoded = try StudyTimeBackup.decoded(from: backup.encoded())

        #expect(decoded == backup)
        #expect(decoded.tasks.first?.sessions.map(\.isOpen) == [false, true])
    }

    @Test func aFileExportedMidRunRestoresTheRunAsFinished() throws {
        let data = try listMidRun().backup().encoded()
        let target = TaskList(store: store)

        try target.restore(StudyTimeBackup.decoded(from: data))

        #expect(target.tasks.first?.sessions.map(\.seconds) == [90, 30])
        #expect(target.tasks.first?.sessions.map(\.isOpen) == [false, false])
        #expect(target.sessionInProgress == nil)
        // What the widget reads, too.
        #expect(TasksStoreDefault(store: store).tasks().first?.sessions.map(\.isOpen) == [false, false])
    }

    /// Files exported before `isOpen` existed have no such key; their
    /// sessions are all finished ones.
    @Test func aFileFromBeforeOpenSessionsLoadsThemAsFinished() throws {
        let json = """
        {
          "version": 1,
          "exportedAt": "2026-09-13T10:00:00.000Z",
          "selectedTaskID": null,
          "tasks": [{
            "id": "\(UUID().uuidString)",
            "name": "Maths",
            "icon": "function",
            "color": "teal",
            "studiedSeconds": 1800,
            "sessions": [{
              "id": "\(UUID().uuidString)",
              "startedAt": "2026-09-13T09:00:00.000Z",
              "endedAt": "2026-09-13T09:30:00.000Z",
              "seconds": 1800
            }]
          }]
        }
        """

        let backup = try StudyTimeBackup.decoded(from: Data(json.utf8))
        #expect(backup.tasks.first?.sessions.map(\.isOpen) == [false])

        let target = TaskList(store: store)
        try target.restore(backup)
        #expect(target.tasks.first?.sessions.map(\.seconds) == [1800])
        #expect(target.tasks.first?.sessions.first?.isOpen == false)
    }

    @Test func anOpenFlagOfTheWrongTypeMakesTheFileUnreadable() throws {
        var data = try listMidRun().backup().encoded()
        let text = try #require(String(data: data, encoding: .utf8))
        data = Data(text.replacingOccurrences(of: #""isOpen" : true"#, with: #""isOpen" : "yes""#).utf8)
        #expect(text.contains(#""isOpen" : true"#), "the encoded format changed; update the replacement")

        #expect(throws: StudyTimeBackupError.unreadable) {
            try StudyTimeBackup.decoded(from: data)
        }
    }

    @Test func datesWithoutFractionalSecondsStillLoad() throws {
        let json = #"{"version": 1, "exportedAt": "2026-09-13T10:00:00Z", "tasks": []}"#

        let backup = try StudyTimeBackup.decoded(from: Data(json.utf8))

        #expect(backup.tasks.isEmpty)
        #expect(backup.selectedTaskID == nil)
    }
}
