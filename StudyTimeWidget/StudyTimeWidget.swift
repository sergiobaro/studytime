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

            if entry.sessions.isEmpty {
                Text("No sessions yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entry.sessions.prefix(layout.maxRows)) { session in
                    row(for: session)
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

    /// What each size has room for. Small and medium are the same height, so
    /// they fit the same number of rows; only medium is wide enough for the
    /// clock times next to the name.
    struct Layout {
        let maxRows: Int
        let showsTimeRange: Bool
        /// Small puts the total on its own line, under the title.
        let stacksTotal: Bool
    }

    var layout: Layout {
        switch family {
        case .systemSmall: Layout(maxRows: 3, showsTimeRange: false, stacksTotal: true)
        default: Layout(maxRows: 3, showsTimeRange: true, stacksTotal: false)
        }
    }

    var hiddenCount: Int {
        max(0, entry.sessions.count - layout.maxRows)
    }

    @ViewBuilder
    var header: some View {
        if layout.stacksTotal {
            Text("Today")
                .font(.headline)
            if !entry.sessions.isEmpty {
                total
                    .font(.title2.bold())
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                Text("Today")
                    .font(.headline)
                Spacer()
                if !entry.sessions.isEmpty {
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

    func row(for session: RecordedSession) -> some View {
        HStack(spacing: 6) {
            TaskIconView(icon: session.taskIcon, color: session.taskColor)
            Text(session.taskName)
                .lineLimit(1)
            Spacer(minLength: 4)
            if layout.showsTimeRange {
                Text(SessionHistory.timeRange(of: session.session))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(
                Duration.seconds(session.session.seconds),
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
        .configurationDisplayName("Today's Sessions")
        .description("Study sessions completed today.")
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