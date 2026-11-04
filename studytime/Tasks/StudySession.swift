import Foundation

/// One run of the clock against a task: when it began, when it last counted a
/// second, and how much time it actually credited.
///
/// `seconds` is not `endedAt - startedAt`: a session survives pausing, so the
/// span can be longer than the time counted.
struct StudySession: Identifiable, Hashable, Codable {
    let id: UUID
    let startedAt: Date
    var endedAt: Date
    var seconds: Int
    /// Whether the clock is still counting into this session, paused or not.
    ///
    /// Stored rather than derived, because only `TaskList` knows which run is
    /// open, and the widget reads the sessions from another process: without
    /// it, a run in progress looks like a finished one.
    var isOpen: Bool

    init(id: UUID = UUID(), startedAt: Date, endedAt: Date, seconds: Int, isOpen: Bool = false) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.seconds = seconds
        self.isOpen = isOpen
    }

    private enum CodingKeys: String, CodingKey {
        case id, startedAt, endedAt, seconds, isOpen
    }

    /// Decoded by hand so sessions stored before `isOpen` existed still load,
    /// as finished: a synthesised decoder throws on the missing key, which
    /// would throw away every task along with it.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.startedAt = try container.decode(Date.self, forKey: .startedAt)
        self.endedAt = try container.decode(Date.self, forKey: .endedAt)
        self.seconds = try container.decode(Int.self, forKey: .seconds)
        self.isOpen = try container.decodeIfPresent(Bool.self, forKey: .isOpen) ?? false
    }
}
