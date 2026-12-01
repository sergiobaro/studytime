import SwiftUI

/// Records a session studied away from the timer: when it started and how
/// long it lasted, and which task it counts towards.
struct AddSessionForm: View {
    let tasks: TaskList
    let dismiss: () -> Void

    /// Starts on the task the clock is counting against, else the first one.
    @State private var taskID: StudyTask.ID?

    /// Defaults to a half-hour that has just finished, the most likely thing
    /// to be catching up on.
    @State private var startedAt = Self.defaultStart(minutes: 30)
    @State private var hours = 0
    @State private var minutes = 30

    init(tasks: TaskList, dismiss: @escaping () -> Void) {
        self.tasks = tasks
        self.dismiss = dismiss
        _taskID = State(initialValue: tasks.selectedTaskID ?? tasks.tasks.first?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Session")
                .font(.headline)

            Form {
                Picker("Task", selection: $taskID) {
                    ForEach(tasks.tasks) { task in
                        Label {
                            Text(task.name)
                        } icon: {
                            task.menuIcon
                        }
                        .tag(StudyTask.ID?.some(task.id))
                    }
                }

                DatePicker("Start", selection: $startedAt, displayedComponents: [.date, .hourAndMinute])

                LabeledContent("Duration") {
                    HStack(spacing: 12) {
                        durationField(value: $hours, range: 0...23, unit: "h")
                        durationField(value: $minutes, range: 0...59, unit: "min")
                    }
                }
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: dismiss)
                    .keyboardShortcut(.cancelAction)
                Button("Add", action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(taskID == nil || totalSeconds <= 0)
            }
        }
        .padding()
        .frame(width: 320)
        .foregroundStyle(Color.primary)
    }

    private func durationField(value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        HStack(spacing: 4) {
            // Labels hidden: inside a `Form` the title is drawn in front of
            // the field, eating the width meant for the number.
            TextField(unit, value: clamped(value, to: range), format: .number)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 44)
            Stepper(unit, value: value, in: range)
                .labelsHidden()
            Text(unit)
                .foregroundStyle(.secondary)
        }
    }

    /// Keeps a typed value inside the stepper's range, so "90 min" can't
    /// slip past it.
    private func clamped(_ value: Binding<Int>, to range: ClosedRange<Int>) -> Binding<Int> {
        Binding(
            get: { value.wrappedValue },
            set: { value.wrappedValue = min(max($0, range.lowerBound), range.upperBound) }
        )
    }

    private var totalSeconds: Int {
        (hours * 60 + minutes) * 60
    }

    private func add() {
        guard let taskID else { return }
        tasks.addSession(to: taskID, startedAt: startedAt, seconds: totalSeconds)
        dismiss()
    }

    /// Now, less the default duration, to the minute — the picker shows no
    /// seconds, so any left over would be invisible in the recorded time.
    private static func defaultStart(minutes: Int) -> Date {
        let start = Date().addingTimeInterval(-Double(minutes * 60))
        let calendar = Calendar.current
        return calendar.dateInterval(of: .minute, for: start)?.start ?? start
    }
}

#Preview {
    let tasks = TaskList(store: InMemoryTasksStore())
    tasks.add(named: "Maths")
    return AddSessionForm(tasks: tasks) {}
}
