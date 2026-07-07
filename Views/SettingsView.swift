import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ExpenseItem.date, order: .reverse) private var allExpenses: [ExpenseItem]

    @State private var viewModel = SettingsViewModel()
    @State private var showClearConfirmation = false

    private var unsyncedCount: Int {
        allExpenses.filter { !$0.isSyncedWithGoogleSheets }.count
    }

    private var totalExpenses: Int {
        allExpenses.count
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Google Sheets URL
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Google Apps Script Web App URL")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        TextField("https://script.google.com/macros/s/.../exec",
                                  text: Binding(get: { viewModel.webAppURL },
                                                set: { viewModel.webAppURL = $0 }))
                            .font(.callout)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                    }

                    Button {
                        Task {
                            await viewModel.testConnection()
                        }
                    } label: {
                        HStack {
                            Text("Test Connection")
                            Spacer()
                            if viewModel.isTestingConnection {
                                ProgressView()
                            } else {
                                connectionStatusIcon
                            }
                        }
                    }
                    .disabled(viewModel.webAppURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if case .connected = viewModel.connectionStatus {
                        Label("Connected successfully!", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    } else if case .failed(let msg) = viewModel.connectionStatus {
                        Label(msg, systemImage: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Google Sheets Sync")
                } footer: {
                    Text("Paste the Web App URL from your Google Apps Script deployment. The GAS code is documented in GoogleSheetsService.swift.")
                }

                // MARK: - Sync Status
                Section {
                    HStack {
                        Label("Total Expenses", systemImage: "list.bullet")
                        Spacer()
                        Text("\(totalExpenses)")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Label("Synced to Sheets", systemImage: "icloud.and.arrow.up.fill")
                        Spacer()
                        Text("\(totalExpenses - unsyncedCount)")
                            .foregroundStyle(.green)
                    }

                    HStack {
                        Label("Pending Sync", systemImage: "icloud.slash")
                        Spacer()
                        Text("\(unsyncedCount)")
                            .foregroundStyle(unsyncedCount > 0 ? .orange : .secondary)
                    }
                } header: {
                    Text("Sync Status")
                }

                // MARK: - Sync Now Button
                Section {
                    Button {
                        Task {
                            await viewModel.syncAllPending(from: allExpenses, modelContext: modelContext)
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if viewModel.isSyncing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Label("Sync Now (\(unsyncedCount) pending)",
                                      systemImage: "arrow.triangle.2.circlepath.icloud")
                            }
                            Spacer()
                        }
                    }
                    .disabled(unsyncedCount == 0 || viewModel.isSyncing)
                    .listRowBackground(Color.blue)
                    .foregroundColor(.white)

                    if let message = viewModel.lastSyncMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let summary = viewModel.syncSummary, summary.failed > 0 {
                        ForEach(summary.errors, id: \.self) { error in
                            Text(error)
                                .font(.caption2)
                                .foregroundStyle(.red)
                        }
                    }
                } header: {
                    Text("Manual Sync")
                } footer: {
                    Text("Sync will be attempted automatically when you add an expense. Use this button to retry any items that failed to sync.")
                }

                // MARK: - Clear All Local Data
                Section {
                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Label("Clear All Local Data", systemImage: "trash")
                            Spacer()
                        }
                    }
                } header: {
                    Text("Danger Zone")
                } footer: {
                    Text("This only removes local data. Your Google Sheets data will not be affected.")
                }
            }
            .navigationTitle("Settings")
            .alert("Clear All Data?", isPresented: $showClearConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete All", role: .destructive) {
                    clearAllData()
                }
            } message: {
                Text("This will delete all \(totalExpenses) expense records from this device. Google Sheets data is safe.")
            }
        }
    }

    // MARK: - Connection Status Icon

    @ViewBuilder
    private var connectionStatusIcon: some View {
        switch viewModel.connectionStatus {
        case .unknown:
            Image(systemName: "circle").foregroundStyle(.secondary)
        case .testing:
            Color.clear
        case .connected:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        }
    }

    // MARK: - Clear Data

    private func clearAllData() {
        for expense in allExpenses {
            modelContext.delete(expense)
        }
        do {
            try modelContext.save()
        } catch {
            print("Failed to clear data: \(error)")
        }
    }
}
