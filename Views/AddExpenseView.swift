import SwiftUI

struct AddExpenseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var amount: Double = 0
    @State private var date: Date = Date()
    @State private var selectedCategory: ExpenseCategory = .other
    @State private var selectedType: ExpenseType = .routine
    @State private var selectedPayment: PaymentMethod = .cash
    @State private var notes: String = ""
    @State private var isSaving = false
    @State private var saveErrorMessage: String?

    private var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && amount > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Details
                Section("Expense Details") {
                    TextField("What did you buy?", text: $title)

                    HStack {
                        Text("Amount")
                        Spacer()
                        TextField("0", value: $amount, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 120)
                    }

                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }

                // MARK: Category
                Section("Category") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                        ForEach(ExpenseCategory.allCases, id: \.self) { category in
                            Button {
                                selectedCategory = category
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(selectedCategory == category
                                                ? colorFromHex(category.colorHex)
                                                : colorFromHex(category.colorHex).opacity(0.15))
                                            .frame(width: 44, height: 44)
                                        Image(systemName: category.systemImage)
                                            .font(.callout)
                                            .foregroundStyle(selectedCategory == category ? .white : colorFromHex(category.colorHex))
                                    }
                                    Text(category.displayName)
                                        .font(.system(size: 10))
                                        .foregroundStyle(selectedCategory == category ? .primary : .secondary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // MARK: Type & Payment
                Section {
                    Picker("Expense Type", selection: $selectedType) {
                        ForEach(ExpenseType.allCases, id: \.self) { type in
                            Label(type.displayName, systemImage: type.systemImage).tag(type)
                        }
                    }

                    Picker("Payment", selection: $selectedPayment) {
                        ForEach(PaymentMethod.allCases, id: \.self) { method in
                            Label(method.displayName, systemImage: method.systemImage).tag(method)
                        }
                    }
                }

                // MARK: Notes
                Section("Notes (Optional)") {
                    TextField("Add a note...", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                // MARK: Save
                Section {
                    Button {
                        saveExpense()
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Label("Save & Sync", systemImage: "icloud.and.arrow.up")
                            }
                            Spacer()
                        }
                    }
                    .disabled(!isFormValid || isSaving)
                }

                if let error = saveErrorMessage {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .keyboard) {
                    HStack {
                        Spacer()
                        Button("Done") {
                            hideKeyboard()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Save

    private func saveExpense() {
        guard isFormValid else { return }
        isSaving = true
        saveErrorMessage = nil

        let expense = ExpenseItem(
            date: date,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            amount: amount,
            category: selectedCategory,
            expenseType: selectedType,
            paymentMethod: selectedPayment,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        modelContext.insert(expense)

        // Save lokal dulu
        do {
            try modelContext.save()
        } catch {
            saveErrorMessage = "Failed to save locally: \(error.localizedDescription)"
            isSaving = false
            return
        }

        // Background sync ke Google Sheets
        let expenseCopy = expense
        Task {
            do {
                try await GoogleSheetsService.shared.syncExpense(expenseCopy)
                expenseCopy.isSyncedWithGoogleSheets = true
                try modelContext.save()
            } catch {
                // Sync gagal, expense tetap tersimpan lokal
                // User bisa sync manual nanti dari Settings
                print("Background sync failed: \(error.localizedDescription)")
            }
        }

        isSaving = false
        dismiss()
    }
}

// MARK: - Keyboard Dismiss Helper

private func hideKeyboard() {
    UIApplication.shared.sendAction(
        #selector(UIResponder.resignFirstResponder),
        to: nil,
        from: nil,
        for: nil
    )
}
