/*
 ╔══════════════════════════════════════════════════════════════════════════════╗
 ║              GOOGLE APPS SCRIPT (GAS) — PASTE INTO SCRIPT EDITOR           ║
 ╚══════════════════════════════════════════════════════════════════════════════╝

 1. Buka Google Spreadsheet lo
 2. Klik Extensions → Apps Script
 3. Hapus semua kode di editor, lalu paste kode di bawah ini
 4. Klik Deploy → New Deployment → Web App
 5. Execute as: "Me"  /  Who has access: "Anyone" (or "Anyone with link")
 6. Copy "Web App URL" (bentuknya https://script.google.com/macros/s/xxx/exec)
 7. Paste URL itu ke Settings tab di app ini

 --- PASTE FROM HERE ---

 function doPost(e) {
   try {
     const data = JSON.parse(e.postData.contents);
     const sheet = SpreadsheetApp.getActiveSpreadsheet().getActiveSheet();

     // Pastikan header column (jalan sekali aja pas sheet kosong)
     if (sheet.getLastRow() === 0) {
       sheet.appendRow([
         "ID", "Date", "Title", "Amount", "Category",
         "Expense Type", "Payment Method", "Notes", "Synced At"
       ]);
     }

     // Append row ke sheet
     sheet.appendRow([
       data.id          || "",
       data.date        || "",
       data.title       || "",
       data.amount      || 0,
       data.category    || "",
       data.expenseType || "",
       data.paymentMethod || "",
       data.notes       || "",
       new Date().toISOString()
     ]);

     return ContentService
       .createTextOutput(JSON.stringify({ success: true, id: data.id }))
       .setMimeType(ContentService.MimeType.JSON);

   } catch (err) {
     return ContentService
       .createTextOutput(JSON.stringify({ success: false, error: err.toString() }))
       .setMimeType(ContentService.MimeType.JSON);
   }
 }

 function doGet(e) {
   // Buat health-check / ping dari app
   return ContentService
     .createTextOutput(JSON.stringify({ status: "ok", sheet: SpreadsheetApp.getActiveSpreadsheet().getName() }))
     .setMimeType(ContentService.MimeType.JSON);
 }

 --- END OF GOOGLE APPS SCRIPT ---
*/

import Foundation

// MARK: - Sync Error Types

enum GoogleSheetsError: LocalizedError {
    case invalidURL
    case networkFailure(underlying: Error)
    case serverError(statusCode: Int, body: String)
    case decodingFailed
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Google Sheets Web App URL. Check your settings."
        case .networkFailure(let error):
            return "Network error: \(error.localizedDescription)"
        case .serverError(let code, let body):
            return "Server returned \(code): \(body)"
        case .decodingFailed:
            return "Failed to decode server response."
        case .encodingFailed:
            return "Failed to encode expense data to JSON."
        }
    }
}

// MARK: - JSON Payload (dikirim ke GAS)

struct ExpensePayload: Codable {
    let id: String
    let date: String
    let title: String
    let amount: Double
    let category: String
    let expenseType: String
    let paymentMethod: String
    let notes: String?
}

// MARK: - Sync Response (diterima dari GAS)

struct SyncResponse: Codable {
    let success: Bool
    let id: String?
    let error: String?
}

// MARK: - Google Sheets Sync Service

@Observable
final class GoogleSheetsService {
    static let shared = GoogleSheetsService()

    private let session: URLSession
    private let dateFormatter: ISO8601DateFormatter

    /// URL disimpan di UserDefaults, bisa di-set dari Settings tab
    var webAppURL: String {
        get { UserDefaults.standard.string(forKey: "gasWebAppURL") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "gasWebAppURL") }
    }

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
        self.dateFormatter = ISO8601DateFormatter()
    }

    // MARK: - Ping (Health Check)

    func pingServer() async throws -> Bool {
        guard let url = URL(string: webAppURL), !webAppURL.isEmpty else {
            throw GoogleSheetsError.invalidURL
        }

        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GoogleSheetsError.serverError(statusCode: 0, body: "Invalid response")
        }

        guard httpResponse.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw GoogleSheetsError.serverError(statusCode: httpResponse.statusCode, body: body)
        }

        return true
    }

    // MARK: - Sync Single Expense

    func syncExpense(_ expense: ExpenseItem) async throws {
        guard let url = URL(string: webAppURL), !webAppURL.isEmpty else {
            throw GoogleSheetsError.invalidURL
        }

        let payload = ExpensePayload(
            id: expense.id.uuidString,
            date: dateFormatter.string(from: expense.date),
            title: expense.title,
            amount: expense.amount,
            category: expense.categoryRaw,
            expenseType: expense.expenseTypeRaw,
            paymentMethod: expense.paymentMethodRaw,
            notes: expense.notes
        )

        let jsonData: Data
        do {
            jsonData = try JSONEncoder().encode(payload)
        } catch {
            throw GoogleSheetsError.encodingFailed
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GoogleSheetsError.serverError(statusCode: 0, body: "Invalid response")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw GoogleSheetsError.serverError(statusCode: httpResponse.statusCode, body: body)
        }

        let syncResponse: SyncResponse
        do {
            syncResponse = try JSONDecoder().decode(SyncResponse.self, from: data)
        } catch {
            throw GoogleSheetsError.decodingFailed
        }

        if !syncResponse.success {
            throw GoogleSheetsError.serverError(
                statusCode: httpResponse.statusCode,
                body: syncResponse.error ?? "Unknown server error"
            )
        }
    }

    // MARK: - Bulk Sync (semua unsynced)

    struct SyncResult {
        let synced: Int
        let failed: Int
        let errors: [String]
    }

    func syncAllPending(_ expenses: [ExpenseItem]) async -> SyncResult {
        var synced = 0
        var failed = 0
        var errors: [String] = []

        for expense in expenses where !expense.isSyncedWithGoogleSheets {
            do {
                try await syncExpense(expense)
                expense.isSyncedWithGoogleSheets = true
                synced += 1
            } catch {
                failed += 1
                errors.append("\(expense.title): \(error.localizedDescription)")
            }
        }

        return SyncResult(synced: synced, failed: failed, errors: errors)
    }
}
