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
        VStack(alignment: .leading, spacing: 6) {
            header

            if entry.tasks.isEmpty {
                Text("Nothing studied yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entry.tasks.prefix(layout.maxRows)) { task in
                    row(for: task)
                }
                if hiddenCount > 0 {
                    Text("+\(hiddenCount) more")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.background, for: .widget)
    }
}

private extension StudyTimeWidgetView {

    /// What each size has room for. Small and medium are the same height, but
    /// small is too narrow to fit the total beside the title, so it stacks the
    /// total underneath — which costs it a row.
    struct Layout {
        let maxRows: Int
        /// Small puts the total on its own line, under the title.
        let stacksTotal: Bool
    }

    var layout: Layout {
        switch family {
        case .systemSmall: Layout(maxRows: 4, stacksTotal: true)
        default: Layout(maxRows: 5, stacksTotal: false)
        }
    }

    var hiddenCount: Int {
        max(0, entry.tasks.count - layout.maxRows)
    }

    @ViewBuilder
    var header: some View {
        if layout.stacksTotal {
            Text("Today")
                .font(.headline)
            if !entry.tasks.isEmpty {
                total
                    .font(.title2.bold())
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text("Today")
                    .font(.headline)
                Spacer()
                if !entry.tasks.isEmpty {
                    total
                        .font(.title3.bold())
                }
            }
        }
    }

    var total: some View {
        Text(Duration.seconds(entry.totalSeconds), format: .units(allowed: [.hours, .minutes]))
            .monospacedDigit()
    }

    func row(for task: TaskEntry) -> some View {
        HStack(spacing: 6) {
            TaskIconView(icon: task.icon, color: task.color)
            Text(task.name)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(
                Duration.seconds(task.seconds),
                format: .units(allowed: [.hours, .minutes], width: .narrow)
            )
            .monospacedDigit()
            .lineLimit(1)
        }
        .font(.caption)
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
