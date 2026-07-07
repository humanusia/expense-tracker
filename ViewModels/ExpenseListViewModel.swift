import Foundation
import SwiftData
import Observation

@Observable
final class ExpenseListViewModel {
    var searchText: String = ""
    var selectedFilter: ExpenseTypeFilter = .all
    var isSyncing = false
    var syncMessage: String?

    enum ExpenseTypeFilter: String, CaseIterable {
        case all = "All"
        case routine = "Routine"
        case nonRoutine = "Non-Routine"
    }

    // MARK: - Grouping

    struct ExpenseGroup: Identifiable {
        let id: String
        let title: String
        let items: [ExpenseItem]
    }

    func groupExpenses(_ expenses: [ExpenseItem]) -> [ExpenseGroup] {
        let filtered = applyFilters(expenses)
        let sorted = filtered.sorted { $0.date > $1.date }
        let calendar = Calendar.current
        let today = Calendar.current.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today

        var groups: [ExpenseGroup] = []
        var remaining = sorted

        // Today
        let todayItems = remaining.filter { $0.normalizedDate == today }
        if !todayItems.isEmpty {
            groups.append(ExpenseGroup(id: "today", title: "Today", items: todayItems))
            remaining.removeAll { $0.normalizedDate == today }
        }

        // Yesterday
        let yesterdayItems = remaining.filter { $0.normalizedDate == yesterday }
        if !yesterdayItems.isEmpty {
            groups.append(ExpenseGroup(id: "yesterday", title: "Yesterday", items: yesterdayItems))
            remaining.removeAll { $0.normalizedDate == yesterday }
        }

        // This Month (sisanya yang masih bulan ini)
        let monthItems = remaining.filter { $0.date >= startOfMonth }
        if !monthItems.isEmpty {
            groups.append(ExpenseGroup(id: "thisMonth", title: "This Month", items: monthItems))
            remaining.removeAll { $0.date >= startOfMonth }
        }

        // Older
        if !remaining.isEmpty {
            groups.append(ExpenseGroup(id: "older", title: "Older", items: remaining))
        }

        return groups
    }

    // MARK: - Filters

    private func applyFilters(_ expenses: [ExpenseItem]) -> [ExpenseItem] {
        var result = expenses

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            result = result.filter { expense in
                expense.title.lowercased().contains(query)
                || expense.notes?.lowercased().contains(query) ?? false
                || expense.category.displayName.lowercased().contains(query)
            }
        }

        switch selectedFilter {
        case .all:
            break
        case .routine:
            result = result.filter { $0.expenseType == .routine }
        case .nonRoutine:
            result = result.filter { $0.expenseType == .nonRoutine }
        }

        return result
    }
}
