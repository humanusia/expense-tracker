import Foundation
import SwiftData
import Observation

// MARK: - Data Aggregates (bukan @Model — hanya struct biasa)

struct CategoryBreakdown: Identifiable {
    var id: String { category.rawValue }
    let category: ExpenseCategory
    var total: Double
}

struct DailyExpensePoint: Identifiable {
    var id: Date { date }
    let date: Date
    var total: Double
}

struct MonthSummary {
    var totalExpenses: Double = 0
    var routineTotal: Double = 0
    var nonRoutineTotal: Double = 0
    var transactionCount: Int = 0
    var pendingSyncCount: Int = 0
}

// MARK: - Dashboard ViewModel

@Observable
final class DashboardViewModel {
    var selectedFilter: ExpenseTypeFilter = .all
    var chartPeriod: ChartPeriod = .last7Days
    var isSyncing = false
    var syncMessage: String?

    enum ExpenseTypeFilter: String, CaseIterable {
        case all = "All"
        case routine = "Routine"
        case nonRoutine = "Non-Routine"
    }

    enum ChartPeriod: String, CaseIterable {
        case last7Days = "7 Days"
        case last30Days = "30 Days"
    }

    /// Compute monthly summary dari array expense
    func computeSummary(from expenses: [ExpenseItem], unsyncedCount: Int) -> MonthSummary {
        let calendar = Calendar.current
        let now = Date()
        guard let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) else {
            return MonthSummary()
        }

        let monthExpenses = expenses.filter { $0.date >= startOfMonth }

        return MonthSummary(
            totalExpenses: monthExpenses.reduce(0) { $0 + $1.amount },
            routineTotal: monthExpenses.filter { $0.expenseType == .routine }.reduce(0) { $0 + $1.amount },
            nonRoutineTotal: monthExpenses.filter { $0.expenseType == .nonRoutine }.reduce(0) { $0 + $1.amount },
            transactionCount: monthExpenses.count,
            pendingSyncCount: unsyncedCount
        )
    }

    /// Category breakdown, sudah difilter
    func computeCategoryBreakdown(from expenses: [ExpenseItem]) -> [CategoryBreakdown] {
        let calendar = Calendar.current
        let now = Date()
        guard let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) else {
            return []
        }

        let filtered = expenses
            .filter { $0.date >= startOfMonth }
            .filter { filterMatches($0) }

        let grouped = Dictionary(grouping: filtered) { $0.category }
        return ExpenseCategory.allCases.compactMap { category in
            guard let items = grouped[category], !items.isEmpty else { return nil }
            return CategoryBreakdown(category: category, total: items.reduce(0) { $0 + $1.amount })
        }.sorted { $0.total > $1.total }
    }

    /// Daily breakdown (7 atau 30 hari terakhir)
    func computeDailyBreakdown(from expenses: [ExpenseItem]) -> [DailyExpensePoint] {
        let calendar = Calendar.current
        let days = chartPeriod == .last7Days ? 7 : 30
        let today = Calendar.current.startOfDay(for: Date())

        guard let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: today) else {
            return []
        }

        let filtered = expenses
            .filter { $0.date >= startDate }
            .filter { filterMatches($0) }

        var result: [DailyExpensePoint] = []
        var current = startDate
        while current <= today {
            let dayStart = current
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            let dayTotal = filtered
                .filter { $0.date >= dayStart && $0.date < dayEnd }
                .reduce(0) { $0 + $1.amount }
            result.append(DailyExpensePoint(date: dayStart, total: dayTotal))
            current = calendar.date(byAdding: .day, value: 1, to: current) ?? current
        }

        return result
    }

    private func filterMatches(_ expense: ExpenseItem) -> Bool {
        switch selectedFilter {
        case .all: return true
        case .routine: return expense.expenseType == .routine
        case .nonRoutine: return expense.expenseType == .nonRoutine
        }
    }
}
