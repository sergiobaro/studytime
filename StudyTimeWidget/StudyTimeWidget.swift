//
//  StudyTimeWidget.swift
//  StudyTimeWidget
//
//  Created by Sergio Baró on 04/11/2026.
//

import WidgetKit
import SwiftUI

struct StudyTimeWidgetView : View {

    let entry: TodayEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today")
                .font(.caption)
                .foregroundStyle(.secondary)

            if entry.tasks.isEmpty {
                Text("Nothing studied yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            } else {
                total
                    .font(.title.bold())
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)

                StackedBar(tasks: entry.tasks)
                    .frame(height: 8)
                    .padding(.vertical, 10)

                legend
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.background, for: .widget)
    }
}

private extension StudyTimeWidgetView {

    /// How many legend cells each size has room for. Medium lays them out in
    /// two columns, small in one.
    struct Layout {
        let columns: Int
        let maxCells: Int
    }

    var layout: Layout {
        switch family {
        case .systemSmall: Layout(columns: 1, maxCells: 3)
        default: Layout(columns: 2, maxCells: 6)
        }
    }

    var legend: some View {
        let (shownTasks, hiddenCount) = Self.legendCells(for: entry.tasks, maxCells: layout.maxCells)
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 16, alignment: .leading),
            count: layout.columns
        )
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 4) {
            ForEach(shownTasks) { task in
                row(for: task)
            }
            if hiddenCount > 0 {
                Text("+\(hiddenCount) more")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    var total: some View {
        Text(Duration.seconds(entry.totalSeconds), format: .units(allowed: [.hours, .minutes], width: .narrow))
            .monospacedDigit()
    }

    func row(for task: TaskEntry) -> some View {
        HStack(spacing: 4) {
            TaskIconView(icon: task.icon, color: task.color)
                .frame(width: 14)
            Text(task.name)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(
                Duration.seconds(task.seconds),
                format: .units(allowed: [.hours, .minutes], width: .narrow)
            )
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .font(.caption)
    }
}

// Internal rather than private so StudyTimeWidgetTests, which compiles this
// file, can call it.
extension StudyTimeWidgetView {

    /// The tasks the legend names, and how many it leaves out. When they
    /// don't all fit, the last cell says how many were left out instead, so
    /// it's clear the bar holds more.
    static func legendCells(for tasks: [TaskEntry], maxCells: Int) -> (shown: [TaskEntry], hidden: Int) {
        guard tasks.count > maxCells else { return (tasks, 0) }
        let shown = Array(tasks.prefix(max(0, maxCells - 1)))
        return (shown, tasks.count - shown.count)
    }
}

/// Today's time as one bar, split into a segment per task sized by its share
/// of the total, in the task's colour.
struct StackedBar: View {

    let tasks: [TaskEntry]

    static let gap: CGFloat = 2
    /// So a task studied for a minute still shows up next to one of hours.
    static let minSegment: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: Self.gap) {
                ForEach(Array(zip(tasks, widths(in: proxy.size.width))), id: \.0.id) { task, width in
                    Rectangle()
                        .fill(task.color.color)
                        .frame(width: width)
                }
            }
            .clipShape(Capsule())
        }
        .accessibilityHidden(true)
    }

    private func widths(in width: CGFloat) -> [CGFloat] {
        Self.segmentWidths(for: tasks.map(\.seconds), in: width)
    }

    /// Each segment's width: its share of the bar once the gaps between
    /// segments are taken out. Small segments get `minSegment` first and the
    /// rest share what's left by time, so the bar still fills exactly.
    static func segmentWidths(
        for seconds: [Int],
        in width: CGFloat,
        gap: CGFloat = Self.gap,
        minSegment: CGFloat = Self.minSegment
    ) -> [CGFloat] {
        let total = CGFloat(seconds.reduce(0, +))
        let available = width - gap * CGFloat(max(0, seconds.count - 1))
        guard total > 0, available > 0 else { return seconds.map { _ in 0 } }

        let raw = seconds.map { available * CGFloat($0) / total }
        let smallCount = raw.filter { $0 < minSegment }.count
        let largeTotal = raw.filter { $0 >= minSegment }.reduce(0, +)
        let remaining = available - minSegment * CGFloat(smallCount)
        // Too narrow to give every small segment its minimum: plain shares.
        guard smallCount > 0, largeTotal > 0, remaining > 0 else { return raw }
        return raw.map { $0 < minSegment ? minSegment : $0 / largeTotal * remaining }
    }
}

struct StudyTimeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: TodayWidgetCenter.widgetKind, provider: TodayProvider()) {
            StudyTimeWidgetView(entry: $0)
        }
        .configurationDisplayName("Today's Study")
        .description("Time studied on each task today.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview("Small", as: .systemSmall) {
    StudyTimeWidget()
} timeline: {
    TodayEntry.placeholder
    TodayEntry(date: .now)
}

#Preview("Medium", as: .systemMedium) {
    StudyTimeWidget()
} timeline: {
    TodayEntry.placeholder
    TodayEntry(date: .now)
}
