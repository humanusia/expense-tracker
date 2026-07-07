import SwiftUI

struct ContentView: View {
    @State private var selectedTab: Tab = .dashboard
    @State private var showAddExpense = false

    enum Tab: String, CaseIterable {
        case dashboard = "Dashboard"
        case expenses = "Expenses"
        case settings = "Settings"

        var systemImage: String {
            switch self {
            case .dashboard: return "chart.pie"
            case .expenses: return "list.bullet.rectangle"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $selectedTab) {
                DashboardView()
                    .tabItem {
                        Label(Tab.dashboard.rawValue, systemImage: Tab.dashboard.systemImage)
                    }
                    .tag(Tab.dashboard)

                ExpenseListView()
                    .tabItem {
                        Label(Tab.expenses.rawValue, systemImage: Tab.expenses.systemImage)
                    }
                    .tag(Tab.expenses)

                SettingsView()
                    .tabItem {
                        Label(Tab.settings.rawValue, systemImage: Tab.settings.systemImage)
                    }
                    .tag(Tab.settings)
            }

            // Floating Add Button (kecuali di Settings tab)
            if selectedTab != .settings {
                Button {
                    showAddExpense = true
                } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(.blue).shadow(color: .blue.opacity(0.3), radius: 8, y: 4))
                }
                .padding(.trailing, 20)
                .padding(.bottom, 20)
            }
        }
        .sheet(isPresented: $showAddExpense) {
            AddExpenseView()
        }
    }
}
