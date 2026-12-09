import SwiftUI
import SwiftData
import Charts

struct StatisticsView: View {
    @Query private var todos: [Todo]
    @Environment(\.dismiss) private var dismiss

    private var snapshot: StatisticsService.StatisticsSnapshot {
        StatisticsService.makeSnapshot(todos: todos)
    }

    var body: some View {
        Group {
            if snapshot.totalTodos == 0 {
                ContentUnavailableView(
                    "还没有统计数据",
                    systemImage: "chart.bar",
                    description: Text("完成任务后这里会出现趋势。")
                )
            } else {
                content
            }
        }
        .frame(minWidth: 560, idealWidth: 620, minHeight: 620)
        .navigationTitle("统计")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { dismiss() }
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                kpiGrid
                trendSection
                projectSection
                tagSection
                streakSection
            }
            .padding()
        }
    }

    // MARK: - KPI

    private var kpiGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
        return LazyVGrid(columns: columns, spacing: 12) {
            KPICard(title: "总任务", value: "\(snapshot.totalTodos)", systemImage: "tray.full")
            KPICard(title: "已完成", value: "\(snapshot.completedTodos)", systemImage: "checkmark.circle")
            KPICard(title: "完成率", value: percentString(snapshot.completionRate), systemImage: "percent")
            KPICard(title: "当前连续", value: "\(snapshot.currentStreak) 天", systemImage: "flame")
        }
    }

    // MARK: - 趋势

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("近 30 天完成趋势")
                .font(Theme.contentTitleFont)

            Chart(snapshot.dailyCompletions) { item in
                AreaMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("完成数", item.count)
                )
                .foregroundStyle(.blue.opacity(0.25))
                .interpolationMethod(.monotone)

                LineMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("完成数", item.count)
                )
                .foregroundStyle(.blue)
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { value in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .frame(height: 180)
        }
    }

    // MARK: - 项目分布

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("项目分布")
                .font(Theme.contentTitleFont)

            if snapshot.projectSlices.isEmpty {
                Text("暂无项目数据")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
            } else {
                Chart(snapshot.projectSlices) { slice in
                    BarMark(
                        x: .value("数量", slice.count),
                        y: .value("项目", slice.name)
                    )
                    .foregroundStyle(Color(hex: slice.colorHex))
                    .annotation(position: .trailing) {
                        Text("\(slice.count)")
                            .font(Theme.microFont)
                            .foregroundStyle(.secondary)
                    }
                }
                .chartXAxis {
                    AxisMarks(position: .bottom)
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: CGFloat(max(120, snapshot.projectSlices.count * 36)))
            }
        }
    }

    // MARK: - 标签分布

    private var tagSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("标签分布")
                .font(Theme.contentTitleFont)

            if snapshot.tagSlices.isEmpty {
                Text("暂无标签数据")
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
            } else {
                Chart(snapshot.tagSlices) { slice in
                    BarMark(
                        x: .value("数量", slice.count),
                        y: .value("标签", slice.name)
                    )
                    .foregroundStyle(Color(hex: slice.colorHex))
                    .annotation(position: .trailing) {
                        Text("\(slice.count)")
                            .font(Theme.microFont)
                            .foregroundStyle(.secondary)
                    }
                }
                .chartXAxis {
                    AxisMarks(position: .bottom)
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: CGFloat(max(120, snapshot.tagSlices.count * 36)))
            }
        }
    }

    // MARK: - 连续

    private var streakSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("连续打卡")
                .font(Theme.contentTitleFont)

            HStack(spacing: 16) {
                streakItem(title: "当前连续", value: snapshot.currentStreak, image: "flame", tint: .orange)
                Divider()
                    .frame(height: 44)
                streakItem(title: "最长连续", value: snapshot.longestStreak, image: "trophy", tint: .yellow)
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }

    private func streakItem(title: String, value: Int, image: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: image)
                .foregroundStyle(tint)
                .font(.title2)
            Text("\(value) 天")
                .font(Theme.contentTitleFont)
            Text(title)
                .font(Theme.captionFont)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 工具

    private func percentString(_ value: Double) -> String {
        let pct = Int((value * 100).rounded())
        return "\(pct)%"
    }
}

// MARK: - KPI 卡片

private struct KPICard: View {
    let title: String
    let value: String
    let systemImage: String

    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(.secondary)
                    .font(Theme.captionFont)
                Text(title)
                    .font(Theme.captionFont)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(Theme.titleFont)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: theme.cornerRadius)
                .fill(.regularMaterial)
        )
    }
}

#Preview {
    NavigationStack {
        StatisticsView()
    }
    .modelContainer(for: [Todo.self, Project.self, Area.self, Tag.self, ChecklistItem.self], inMemory: true)
}
