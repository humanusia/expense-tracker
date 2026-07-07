import Foundation
import SwiftData
import Observation

@Observable
final class SettingsViewModel {
    var webAppURL: String {
        get { UserDefaults.standard.string(forKey: "gasWebAppURL") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "gasWebAppURL") }
    }

    var isTestingConnection = false
    var isSyncing = false
    var connectionStatus: ConnectionStatus = .unknown
    var lastSyncMessage: String?
    var syncSummary: GoogleSheetsService.SyncResult?

    enum ConnectionStatus {
        case unknown
        case testing
        case connected
        case failed(String)
    }

    // MARK: - Test Connection

    func testConnection() async {
        connectionStatus = .testing
        isTestingConnection = true

        do {
            let ok = try await GoogleSheetsService.shared.pingServer()
            connectionStatus = ok ? .connected : .failed("Server not reachable")
        } catch {
            connectionStatus = .failed(error.localizedDescription)
        }

        isTestingConnection = false
    }

    // MARK: - Sync All Pending

    func syncAllPending(from expenses: [ExpenseItem], modelContext: ModelContext) async {
        isSyncing = true
        lastSyncMessage = nil

        let pending = expenses.filter { !$0.isSyncedWithGoogleSheets }

        guard !pending.isEmpty else {
            lastSyncMessage = "All expenses are already synced."
            isSyncing = false
            return
        }

        let result = await GoogleSheetsService.shared.syncAllPending(pending)

        // Save context setelah sync
        do {
            try modelContext.save()
        } catch {
            lastSyncMessage = "Warning: sync succeeded but local save failed."
        }

        syncSummary = result

        if result.failed == 0 {
            lastSyncMessage = "✅ \(result.synced) item(s) synced successfully."
        } else {
            lastSyncMessage = "⚠️ \(result.synced) synced, \(result.failed) failed."
        }

        isSyncing = false
    }
}
