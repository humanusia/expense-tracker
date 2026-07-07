import SwiftUI
import SwiftData
import Charts

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ExpenseItem.date, order: .reverse) private var allExpenses: [ExpenseItem]

    @State private var viewModel = DashboardViewModel()

    private var unsyncedCount: Int {
        allExpenses.filter { !$0.isSyncedWithGoogleSheets }.count
    }

    private var summary: MonthSummary {
        viewModel.computeSummary(from: allExpenses, unsyncedCount: unsyncedCount)
    }

    private var categoryData: [CategoryBreakdown] {
        viewModel.computeCategoryBreakdown(from: allExpenses)
    }

    private var dailyData: [DailyExpensePoint] {
        viewModel.computeDailyBreakdown(from: allExpenses)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Summary cards
                    summaryCardsSection

                    // Filter pills
                    filterPills

                    // Category donut chart
                    categoryChartSection

                    // Daily trend chart
                    dailyTrendSection

                    // Quick stats
                    quickStatsSection
                }
                .padding(.vertical)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Summary Cards

    private var summaryCardsSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                SummaryCard(
                    title: "This Month",
                    value: formatCurrency(summary.totalExpenses),
                    icon: "dollarsign.circle.fill",
                    color: .blue
                )
                SummaryCard(
                    title: "Transactions",
                    value: "\(summary.transactionCount)",
                    icon: "list.clipboard.fill",
                    color: .purple
                )
            }

            HStack(spacing: 10) {
                SummaryCard(
                    title: "Routine",
                    value: formatCurrency(summary.routineTotal),
                    icon: "arrow.triangle.2.circlepath",
                    color: .green
                )
                SummaryCard(
                    title: "Non-Routine",
                    value: formatCurrency(summary.nonRoutineTotal),
                    icon: "exclamationmark.triangle.fill",
                    color: .orange
                )
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Filter Pills

    private var filterPills: some View {
        HStack(spacing: 8) {
            ForEach(DashboardViewModel.ExpenseTypeFilter.allCases, id: \.self) { filter in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.selectedFilter = filter
                    }
                } label: {
                    Text(filter.rawValue)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(viewModel.selectedFilter == filter ? Color.blue : Color(.systemGray5))
                        )
                        .foregroundStyle(viewModel.selectedFilter == filter ? .white : .primary)
                }
            }

            Spacer()

            Picker("Period", selection: $viewModel.chartPeriod) {
                ForEach(DashboardViewModel.ChartPeriod.allCases, id: \.self) { period in
                    Text(period.rawValue).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 150)
        }
        .padding(.horizontal)
    }

    // MARK: - Category Chart

    private var categoryChartSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("By Category")
                .font(.headline)
                .padding(.horizontal)

            if categoryData.isEmpty {
                emptyChartView(message: "No expenses this month")
            } else {
                Chart {
                    ForEach(categoryData) { item in
                        SectorMark(
                            angle: .value("Amount", item.total),
                            innerRadius: .ratio(0.5),
                            angularInset: 1.0
                        )
                        .foregroundStyle(colorFromHex(item.category.colorHex))
                    }
                }
                .frame(height: 200)
                .padding(.horizontal)

                // Legend
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(categoryData) { item in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(colorFromHex(item.category.colorHex))
                                .frame(width: 8, height: 8)
                            Text(item.category.displayName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical)
        .background(RoundedRectangle(cornerRadius: 16).fill(.regularMaterial))
        .padding(.horizontal)
    }

    // MARK: - Daily Trend Chart

    private var dailyTrendSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily Trend")
                .font(.headline)
                .padding(.horizontal)

            if dailyData.isEmpty {
                emptyChartView(message: "No data for this period")
            } else {
                Chart {
                    ForEach(dailyData) { point in
                        BarMark(
                            x: .value("Date", point.date.formatted("MM/dd")),
                            y: .value("Amount", point.total)
                        )
                        .foregroundStyle(
                            .linearGradient(
                                colors: [.blue, .blue.opacity(0.4)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .cornerRadius(4)
                    }
                }
                .frame(height: 180)
                .padding(.horizontal)
            }
        }
        .padding(.vertical)
        .background(RoundedRectangle(cornerRadius: 16).fill(.regularMaterial))
        .padding(.horizontal)
    }

    // MARK: - Quick Stats

    private var quickStatsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sync Status")
                .font(.headline)
            HStack(spacing: 12) {
                Image(systemName: unsyncedCount == 0 ? "icloud.and.arrow.up.fill" : "icloud.slash.fill")
                    .foregroundStyle(unsyncedCount == 0 ? .green : .orange)
                Text(unsyncedCount == 0
                    ? "All synced to Google Sheets"
                    : "\(unsyncedCount) item(s) pending sync")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(.regularMaterial))
        .padding(.horizontal)
    }

    // MARK: - Empty

    private func emptyChartView(message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.bar.xaxis")
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 160)
    }
}

// MARK: - Summary Card Component

struct SummaryCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .font(.title3)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(.primary)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(.regularMaterial))
    }
}

// MARK: - Color Helper

private func colorFromHex(_ hex: String) -> Color {
    let sanitized = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    var int: UInt64 = 0
    guard Scanner(string: sanitized).scanHexInt64(&int) else { return .blue }
    let r = Double((int >> 16) & 0xFF) / 255.0
    let g = Double((int >> 8) & 0xFF) / 255.0
    let b = Double(int & 0xFF) / 255.0
    return Color(red: r, green: g, blue: b)
}
