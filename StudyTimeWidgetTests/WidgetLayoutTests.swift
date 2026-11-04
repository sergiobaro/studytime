import Foundation
import Testing

/// How the Today widget's stacked bar splits its width between tasks.
struct SegmentWidthsTests {

    private func widths(_ seconds: [Int], in width: CGFloat) -> [CGFloat] {
        StackedBar.segmentWidths(for: seconds, in: width, gap: 2, minSegment: 3)
    }

    private func filled(_ widths: [CGFloat]) -> CGFloat {
        widths.reduce(0, +) + 2 * CGFloat(max(0, widths.count - 1))
    }

    @Test func oneTaskFillsTheWholeBar() {
        #expect(widths([600], in: 100) == [100])
    }

    @Test func segmentsAreSizedByShareOfTime() {
        // 204 points once the two gaps are out, split 1:2:3.
        let result = widths([60, 120, 180], in: 208)

        #expect(result == [34, 68, 102])
    }

    @Test func segmentsAndGapsFillTheBarExactly() {
        let result = widths([136 * 60, 24 * 60, 23 * 60, 16 * 60], in: 293)

        #expect(abs(filled(result) - 293) < 0.001)
    }

    /// A minute next to several hours would round to nothing.
    @Test func aTinyTaskStillGetsTheMinimumSegment() {
        let result = widths([5 * 3600, 60], in: 200)

        #expect(result[1] == 3)
        #expect(abs(filled(result) - 200) < 0.001)
    }

    @Test func noTimeAtAllGivesEmptySegments() {
        #expect(widths([0, 0], in: 100) == [0, 0])
    }

    @Test func noTasksGivesNoSegments() {
        #expect(widths([], in: 100).isEmpty)
    }

    /// Narrower than the gaps themselves: nothing sensible to draw.
    @Test func aBarNarrowerThanItsGapsGivesEmptySegments() {
        #expect(widths([60, 60, 60], in: 3) == [0, 0, 0])
    }

    /// Too many tasks for each to get the minimum: they share by time
    /// instead, rather than overflowing the bar.
    @Test func tooManyTasksForTheMinimumShareByTime() {
        let result = widths(Array(repeating: 60, count: 20), in: 60)

        #expect(abs(filled(result) - 60) < 0.001)
    }
}

/// Which tasks the Today widget's legend names when they don't all fit.
struct LegendCellsTests {

    private func tasks(_ count: Int) -> [TaskEntry] {
        (0..<count).map {
            TaskEntry(id: UUID(), name: "Task \($0)", icon: .book, color: .blue, seconds: 60)
        }
    }

    @Test func everyTaskShowsWhenTheyFit() {
        let all = tasks(6)
        let (shown, hidden) = StudyTimeWidgetView.legendCells(for: all, maxCells: 6)

        #expect(shown.map(\.id) == all.map(\.id))
        #expect(hidden == 0)
    }

    /// The last cell turns into "+N more", so one fewer task is named.
    @Test func oneTooManyTurnsTheLastCellIntoMore() {
        let all = tasks(7)
        let (shown, hidden) = StudyTimeWidgetView.legendCells(for: all, maxCells: 6)

        #expect(shown.map(\.id) == all.prefix(5).map(\.id))
        #expect(hidden == 2)
    }

    @Test func theSmallSizeKeepsTwoAndCountsTheRest() {
        let (shown, hidden) = StudyTimeWidgetView.legendCells(for: tasks(10), maxCells: 3)

        #expect(shown.count == 2)
        #expect(hidden == 8)
    }

    @Test func noTasksShowNothing() {
        let (shown, hidden) = StudyTimeWidgetView.legendCells(for: [], maxCells: 6)

        #expect(shown.isEmpty)
        #expect(hidden == 0)
    }
}
