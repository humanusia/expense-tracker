import SwiftUI
import SwiftData

struct ExpenseListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ExpenseItem.date, order: .reverse) private var allExpenses: [ExpenseItem]

    @State private var viewModel = ExpenseListViewModel()
    @State private var showAddSheet = false

    private var groupedExpenses: [ExpenseListViewModel.ExpenseGroup] {
        viewModel.groupExpenses(allExpenses)
    }

    var body: some View {
        NavigationStack {
            Group {
                if allExpenses.isEmpty {
                    emptyStateView
                } else {
                    expenseListContent
                }
            }
            .navigationTitle("Expenses")
            .searchable(text: $viewModel.searchText, prompt: "Search title, notes, category...")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddExpenseView()
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 52))
                .foregroundStyle(.secondary.opacity(0.5))
            Text("No expenses yet")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
            Text("Tap + to add your first expense.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)

            Button {
                showAddSheet = true
            } label: {
                Label("Add Expense", systemImage: "plus.circle.fill")
                    .font(.body.weight(.medium))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.blue))
                    .foregroundColor(.white)
            }
            .padding(.top, 8)
            Spacer()
        }
    }

    // MARK: - List

    private var expenseListContent: some View {
        List {
            // Filter chips di atas list
            Section {
                filterChips
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

            // Expense groups
            ForEach(groupedExpenses) { group in
                Section {
                    ForEach(group.items) { expense in
                        expenseRow(expense)
                    }
                    .onDelete { offsets in
                        deleteExpenses(in: group.items, at: offsets)
                    }
                } header: {
                    Text(group.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Filter Chips

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExpenseListViewModel.ExpenseTypeFilter.allCases, id: \.self) { filter in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.selectedFilter = filter
                        }
                    } label: {
                        Text(filter.rawValue)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(viewModel.selectedFilter == filter ? Color.blue : Color(.systemGray5))
                            )
                            .foregroundStyle(viewModel.selectedFilter == filter ? .white : .primary)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Expense Row

    private func expenseRow(_ expense: ExpenseItem) -> some View {
        HStack(spacing: 12) {
            // Category icon
            ZStack {
                Circle()
                    .fill(colorFromHex(expense.category.colorHex).opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: expense.category.systemImage)
                    .font(.callout)
                    .foregroundStyle(colorFromHex(expense.category.colorHex))
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(expense.title)
                        .font(.body.weight(.medium))
                        .lineLimit(1)

                    // Type badge
                    Text(expense.expenseType.rawValue)
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(expense.expenseType == .routine ? .blue.opacity(0.12) : .orange.opacity(0.12))
                        )
                        .foregroundStyle(expense.expenseType == .routine ? .blue : .orange)
                }

                HStack(spacing: 6) {
                    Text(expense.date.shortFormatted)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Image(systemName: expense.paymentMethod.systemImage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(expense.paymentMethod.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(formatCurrency(expense.amount))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)

                // Sync indicator
                Image(systemName: expense.isSyncedWithGoogleSheets ? "icloud.and.arrow.up.fill" : "icloud.slash")
                    .font(.caption2)
                    .foregroundStyle(expense.isSyncedWithGoogleSheets ? .green : .orange.opacity(0.6))
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Delete

    private func deleteExpenses(in items: [ExpenseItem], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(items[index])
        }
        do {
            try modelContext.save()
        } catch {
            print("Failed to delete expense: \(error)")
        }
    }
}
