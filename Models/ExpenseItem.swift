import Foundation
import SwiftData

// MARK: - Enums

enum ExpenseType: String, CaseIterable, Codable {
    case routine = "Routine"
    case nonRoutine = "Non-Routine"

    var displayName: String { rawValue }

    var systemImage: String {
        switch self {
        case .routine: return "arrow.triangle.2.circlepath"
        case .nonRoutine: return "exclamationmark.triangle"
        }
    }

    var colorName: String {
        switch self {
        case .routine: return "blue"
        case .nonRoutine: return "orange"
        }
    }
}

enum ExpenseCategory: String, CaseIterable, Codable {
    case food = "Food"
    case utilities = "Utilities"
    case transportation = "Transportation"
    case entertainment = "Entertainment"
    case shopping = "Shopping"
    case healthcare = "Healthcare"
    case education = "Education"
    case other = "Other"

    var displayName: String { rawValue }

    var systemImage: String {
        switch self {
        case .food: return "fork.knife"
        case .utilities: return "bolt.horizontal"
        case .transportation: return "car"
        case .entertainment: return "play.tv"
        case .shopping: return "bag"
        case .healthcare: return "cross.case"
        case .education: return "book"
        case .other: return "ellipsis.circle"
        }
    }

    var colorHex: String {
        switch self {
        case .food: return "#FF6B6B"
        case .utilities: return "#FFD93D"
        case .transportation: return "#6BCB77"
        case .entertainment: return "#4D96FF"
        case .shopping: return "#FF8C32"
        case .healthcare: return "#FF5D8F"
        case .education: return "#845EC2"
        case .other: return "#B0A8B9"
        }
    }
}

enum PaymentMethod: String, CaseIterable, Codable {
    case cash = "Cash"
    case bankTransfer = "Bank Transfer"
    case eWallet = "E-Wallet"
    case creditCard = "Credit Card"

    var displayName: String { rawValue }

    var systemImage: String {
        switch self {
        case .cash: return "banknote"
        case .bankTransfer: return "building.columns"
        case .eWallet: return "wallet.pass"
        case .creditCard: return "creditcard"
        }
    }
}

// MARK: - ExpenseItem Model

@Model
final class ExpenseItem {
    @Attribute(.unique) var id: UUID
    var date: Date
    var title: String
    var amount: Double
    var categoryRaw: String
    var expenseTypeRaw: String
    var paymentMethodRaw: String
    var notes: String?
    var isSyncedWithGoogleSheets: Bool

    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var expenseType: ExpenseType {
        get { ExpenseType(rawValue: expenseTypeRaw) ?? .routine }
        set { expenseTypeRaw = newValue.rawValue }
    }

    var paymentMethod: PaymentMethod {
        get { PaymentMethod(rawValue: paymentMethodRaw) ?? .cash }
        set { paymentMethodRaw = newValue.rawValue }
    }

    var normalizedDate: Date {
        Calendar.current.startOfDay(for: date)
    }

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        title: String,
        amount: Double,
        category: ExpenseCategory = .other,
        expenseType: ExpenseType = .routine,
        paymentMethod: PaymentMethod = .cash,
        notes: String? = nil,
        isSyncedWithGoogleSheets: Bool = false
    ) {
        self.id = id
        self.date = Calendar.current.startOfDay(for: date)
        self.title = title
        self.amount = amount
        self.categoryRaw = category.rawValue
        self.expenseTypeRaw = expenseType.rawValue
        self.paymentMethodRaw = paymentMethod.rawValue
        self.notes = notes
        self.isSyncedWithGoogleSheets = isSyncedWithGoogleSheets
    }
}
